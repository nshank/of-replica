# Adds and removes Google reviewer addresses. Each change needs a live GitHub admin permission on
# the repository and leaves a security audit record.
class RepositoryReviewerEntriesController < ApplicationController
  before_action :authorize_repository
  before_action -> { enforce_security_rate_limit(:repository_reviewers) }
  rescue_from GithubClient::Error, with: -> { head :service_unavailable }
  rescue_from ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique, ActionController::ParameterMissing,
    with: :invalid_reviewer

  # @route POST /repositories/:repository_github_id/reviewers/entries (repository_reviewers_entries)
  def create
    return redirect_to(reviewers_path, alert: t("repository_reviewers.disabled"), status: :see_other) if !GoogleSignIn.enabled?

    email = params.require(:reviewer).permit(:email)[:email].to_s
    reviewer = nil
    RepositoryReviewer.transaction do
      reviewer = RepositoryReviewer.create!(repository: @repository, email:, added_by: Current.user)
      record_security_audit(outcome: "succeeded", context: { repository_reviewer_id: reviewer.id })
    end
    redirect_to reviewers_path, notice: t("repository_reviewers.added", email: reviewer.email), status: :see_other
  end

  # @route DELETE /repositories/:repository_github_id/reviewers/entries/:id (repository_reviewers_entry)
  def destroy
    reviewer = RepositoryReviewer.find_by!(repository: @repository, id: params[:id])
    RepositoryReviewer.transaction do
      reviewer.destroy!
      record_security_audit(outcome: "succeeded", context: { repository_reviewer_id: reviewer.id })
    end
    redirect_to reviewers_path, notice: t("repository_reviewers.removed", email: reviewer.email), status: :see_other
  end

  private

  def security_audit_action
    { "create" => "repository_reviewer.add", "destroy" => "repository_reviewer.remove" }[action_name]
  end

  # Direct requests cannot bypass a current GitHub admin permission on this repository.
  def authorize_repository
    @repository = Repository.find_by_route_id!(params[:repository_github_id])
    allowed = !@repository.local? &&
      @repository.authorization.authorized?(Current.user, minimum: :admin, fresh: true)
    head :not_found if !allowed
  end

  def reviewers_path
    repository_reviewers_path(@repository.route_id)
  end

  # Reports the first validation problem without echoing other submitted data.
  def invalid_reviewer(error = nil)
    record_security_audit(outcome: "failed")
    message = error.respond_to?(:record) && error.record ? error.record.errors.full_messages.first : nil
    redirect_to reviewers_path, alert: message || t("repository_reviewers.invalid"), status: :see_other
  end
end
