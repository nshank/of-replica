# Starts Google sign-in for reviewers without GitHub accounts and turns an admitted reviewer into
# a browser session. GitHub sign-in is unchanged; see docs/google-sign-in.md.
class GoogleAuthenticationsController < ApplicationController
  allow_unauthenticated_access
  before_action -> { enforce_security_rate_limit(:oauth_initiation, identity: trusted_request_ip) }, only: :create
  before_action -> { enforce_security_rate_limit(:oauth_callback, identity: trusted_request_ip) }, only: :callback
  before_action -> { head :not_found if !GoogleSignIn.enabled? }

  # @route POST /auth/google (google_authentication)
  def create
    pending = {}
    url = GoogleSignIn.authorize_url(pending)
    session.delete(:hub_admin_enrollment_proof)
    session.delete(:fresh_authorization_id)
    session.update(pending)
    response.location = url
    head :found
  end

  # @route GET /auth/google/callback (google_authentication_callback)
  def callback
    generation = session[:google_oauth_generation]
    user = GoogleSignIn.authenticate!(session, code: params[:code], state: params[:state])
    return_to = authentication_return_to
    start_new_session_for(user, generation:)
    show_welcome = user.consume_welcome_sign_in!
    redirect_to return_to || (show_welcome ? welcome_path : repositories_path)
  rescue SessionRevocation::Superseded
    reset_session
    redirect_to root_path, alert: t("authentication.sessions_ended"), status: :see_other
  rescue User::RepositoryAccessDenied
    redirect_to root_path, alert: t("authentication.reviewer_not_listed")
  rescue User::AdmissionDenied, GoogleSignIn::Error
    redirect_to root_path, alert: t("authentication.google_failure")
  ensure
    GoogleSignIn.discard!(session)
  end
end
