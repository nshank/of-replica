# Signs reviewers in through stubbed Google endpoints with ID tokens signed by a test key.
module GoogleSignInStubs
  extend ActiveSupport::Concern

  GOOGLE_TEST_KEY = OpenSSL::PKey::RSA.generate(2048)
  GOOGLE_TEST_KID = "replica-test-key".freeze
  GOOGLE_CLIENT_ID = "test-client.apps.googleusercontent.com".freeze

  included do
    teardown { Rails.configuration.x.google_sign_in = @previous_google_sign_in if defined?(@previous_google_sign_in) }
  end

  private

  # Turns on Google sign-in for this test only.
  def enable_google_sign_in(domain: "example.org")
    @previous_google_sign_in = Rails.configuration.x.google_sign_in unless defined?(@previous_google_sign_in)
    Rails.configuration.x.google_sign_in = {
      client_id: GOOGLE_CLIENT_ID, client_secret: "test-client-secret", allowed_domain: domain
    }
  end

  # Starts Google sign-in, answers it with a signed ID token, and follows the callback.
  def sign_in_with_google(email:, sub: "google-#{email}", **claim_overrides)
    post google_authentication_path
    query = Rack::Utils.parse_query(URI(response.location).query)
    stub_google_tokens(google_claims(email:, sub:, nonce: query.fetch("nonce"), **claim_overrides))
    get google_authentication_callback_path, params: { code: "google-code", state: query.fetch("state") }
  end

  def google_claims(email:, sub:, nonce:, **overrides)
    {
      "iss" => "https://accounts.google.com",
      "aud" => GOOGLE_CLIENT_ID,
      "sub" => sub,
      "email" => email,
      "email_verified" => true,
      "hd" => email.split("@").last,
      "name" => "Test Reviewer",
      "nonce" => nonce,
      "iat" => Time.current.to_i,
      "exp" => 10.minutes.from_now.to_i
    }.merge(overrides.transform_keys(&:to_s))
  end

  # Stubs the token exchange and Google's published signing keys.
  def stub_google_tokens(claims, key: GOOGLE_TEST_KEY)
    id_token = JWT.encode(claims, key, "RS256", { kid: GOOGLE_TEST_KID })
    stub_request(:post, GoogleSignIn::TOKEN_URL)
      .with(body: hash_including("code" => "google-code", "grant_type" => "authorization_code"))
      .to_return \
        status: 200,
        body: JSON.generate(id_token:, access_token: "google-access-token"),
        headers: { "Content-Type" => "application/json" }
    jwk = JWT::JWK.new(GOOGLE_TEST_KEY, kid: GOOGLE_TEST_KID)
    stub_request(:get, GoogleSignIn::KEYS_URL)
      .to_return \
        status: 200,
        body: JSON.generate(keys: [ jwk.export ]),
        headers: { "Content-Type" => "application/json" }
  end
end
