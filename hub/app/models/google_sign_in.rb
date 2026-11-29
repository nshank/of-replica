require "net/http"

# Signs in reviewers who have no GitHub account with their Google Workspace identity. It is off
# unless all three REPLICA_GOOGLE_* settings are present, and it admits only verified addresses
# in the allowed domain that a repository administrator added as a reviewer.
class GoogleSignIn
  class Error < StandardError; end
  class InvalidState < Error; end
  class InvalidIdentity < Error; end

  MAXIMUM_AGE = 15.minutes
  AUTHORIZE_URL = "https://accounts.google.com/o/oauth2/v2/auth".freeze
  TOKEN_URL = "https://oauth2.googleapis.com/token".freeze
  KEYS_URL = "https://www.googleapis.com/oauth2/v3/certs".freeze
  ISSUERS = [ "https://accounts.google.com", "accounts.google.com" ].freeze
  KEYS_CACHE_KEY = "google-sign-in/signing-keys".freeze
  KEYS_TTL = 1.hour
  SESSION_KEYS = %i[google_oauth_state google_oauth_verifier google_oauth_nonce
    google_oauth_started_at google_oauth_generation].freeze
  DOMAIN_FORMAT = /\A(?=.{1,253}\z)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}\z/

  class << self
    # Reports whether this deployment configured Google sign-in. Local mode keeps one identity.
    def enabled?
      !LocalDevelopment.enabled? && client_id.present? && client_secret.present? && allowed_domain.present?
    end

    def client_id = settings[:client_id].presence
    def client_secret = settings[:client_secret].presence

    # The single Google Workspace domain whose verified addresses may become reviewers.
    def allowed_domain = settings[:allowed_domain].to_s.downcase.presence

    # Lowercases an address and reports nil unless it belongs to the allowed domain.
    def normalize_email(value)
      email = value.to_s.strip.downcase
      local, domain = email.split("@", 2)
      return if local.blank? || domain.blank? || email.length > 254 || email.count("@") != 1
      return if !local.match?(/\A[a-z0-9.!#$%&'*+\/=?^_`{|}~-]+\z/) || allowed_domain.nil?

      domain == allowed_domain ? email : nil
    end

    # Starts the OAuth code flow with one-use state, nonce, and PKCE kept in the encrypted cookie.
    def authorize_url(browser_session)
      raise Error, "Google sign-in is not configured" if !enabled?

      state = SecureRandom.urlsafe_base64(32)
      verifier = SecureRandom.urlsafe_base64(64)
      nonce = SecureRandom.urlsafe_base64(32)
      browser_session[:google_oauth_state] = state
      browser_session[:google_oauth_verifier] = verifier
      browser_session[:google_oauth_nonce] = nonce
      browser_session[:google_oauth_started_at] = Time.current.to_i
      browser_session[:google_oauth_generation] = SessionRevocation.current.generation

      query = {
        client_id:,
        redirect_uri:,
        response_type: "code",
        scope: "openid email profile",
        state:,
        nonce:,
        hd: allowed_domain,
        prompt: "select_account",
        code_challenge: Base64.urlsafe_encode64(Digest::SHA256.digest(verifier), padding: false),
        code_challenge_method: "S256"
      }
      "#{AUTHORIZE_URL}?#{query.to_query}"
    end

    # Verifies one callback and returns the admitted reviewer. State is consumed before any request.
    def authenticate!(browser_session, code:, state:)
      raise InvalidState, "Google sign-in is not configured" if !enabled?

      verifier, nonce = verify_state!(browser_session, state)
      raise InvalidState, "Google returned no authorization code" if !code.is_a?(String) || code.empty?

      claims = verified_claims!(exchange_code(code, verifier), nonce:)
      User.admit_google!(
        sub: claims.fetch("sub"),
        email: claims.fetch("email"),
        name: claims["name"],
        avatar_url: claims["picture"]
      )
    ensure
      discard!(browser_session)
    end

    # Removes every value a Google sign-in stored, including after failures.
    def discard!(browser_session)
      SESSION_KEYS.each { browser_session.delete(_1) }
    end

    # Checks a signed ID token and returns its claims for an allowed, verified address.
    def verified_claims!(id_token, nonce:)
      raise InvalidIdentity, "Google returned no ID token" if !id_token.is_a?(String) || id_token.empty?

      claims, = JWT.decode(
        id_token, nil, true,
        algorithms: [ "RS256" ],
        jwks: method(:signing_keys),
        iss: ISSUERS, verify_iss: true,
        aud: client_id, verify_aud: true,
        verify_expiration: true, verify_iat: true,
        leeway: 30
      )
      if !ActiveSupport::SecurityUtils.secure_compare(claims["nonce"].to_s, nonce.to_s)
        raise InvalidIdentity, "Google returned a token for another sign-in"
      end
      if claims["email_verified"] != true || claims["hd"].to_s.downcase != allowed_domain
        raise InvalidIdentity, "Google returned an unverified or outside address"
      end
      if normalize_email(claims["email"]).nil? || !claims["sub"].is_a?(String) || claims["sub"].empty?
        raise InvalidIdentity, "Google returned an invalid identity"
      end

      claims
    rescue JWT::DecodeError => error
      raise InvalidIdentity, "Google returned an invalid ID token: #{error.class.name.demodulize}"
    end

    private

    def settings = Rails.configuration.x.google_sign_in || {}

    def redirect_uri = "#{Rails.configuration.x.hub_origin.delete_suffix("/")}/auth/google/callback"

    # Confirms Google returned the state Hub created, within the age limit and sign-out generation.
    def verify_state!(browser_session, submitted)
      expected = browser_session[:google_oauth_state].to_s
      started_at = browser_session[:google_oauth_started_at]
      verifier = browser_session[:google_oauth_verifier]
      nonce = browser_session[:google_oauth_nonce]
      fresh = started_at.present? && Time.current.to_i - started_at.to_i <= MAXIMUM_AGE
      matches = expected.present? && expected.bytesize == submitted.to_s.bytesize &&
        ActiveSupport::SecurityUtils.secure_compare(expected, submitted.to_s)
      raise InvalidState, "Invalid or expired OAuth state" if !fresh || !matches || verifier.blank? || nonce.blank?

      generation = browser_session[:google_oauth_generation]
      raise SessionRevocation::Superseded if !generation.is_a?(Integer) ||
        generation != SessionRevocation.current.generation

      discard!(browser_session)
      [ verifier, nonce ]
    end

    # Exchanges one authorization code for tokens and returns the ID token.
    def exchange_code(code, verifier)
      body = post_form(TOKEN_URL, {
        code:,
        client_id:,
        client_secret:,
        redirect_uri:,
        grant_type: "authorization_code",
        code_verifier: verifier
      })
      body["id_token"]
    end

    # Returns Google's current signing keys, refreshing once when a token names an unknown key.
    def signing_keys(options)
      Rails.cache.delete(KEYS_CACHE_KEY) if options[:kid_not_found] && options[:invalidate]
      Rails.cache.fetch(KEYS_CACHE_KEY, expires_in: KEYS_TTL) { get_json(KEYS_URL) }
    end

    def post_form(url, form)
      uri = URI(url)
      request = Net::HTTP::Post.new(uri)
      request.set_form_data(form)
      send_request(uri, request)
    end

    def get_json(url)
      uri = URI(url)
      send_request(uri, Net::HTTP::Get.new(uri))
    end

    def send_request(uri, request)
      request["Accept"] = "application/json"
      request["User-Agent"] = "replica-hub"
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        http.request(request)
      end
      raise Error, "Google returned HTTP #{response.code}" if !response.is_a?(Net::HTTPSuccess)

      parsed = JSON.parse(response.body)
      raise Error, "Google returned an unexpected response" if !parsed.is_a?(Hash)

      parsed
    rescue JSON::ParserError
      raise Error, "Google returned invalid JSON"
    rescue SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => error
      raise Error, "Google request failed: #{error.class.name}"
    end
  end
end
