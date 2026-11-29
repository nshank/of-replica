# Shows a repository administrator the Google addresses allowed to review its prototypes.
class RepositoryReviewersController < SuperglueController
  include HasRepositoryWorkspace

  rescue_from GithubClient::Error, with: -> { head :service_unavailable }

  # @route GET /repositories/:repository_github_id/reviewers (repository_reviewers)
  def show
    load_repository_workspace(fresh: true)
    return if performed?
    return head :not_found if !@repository.authorization.sufficient?(@repository_permission, minimum: :admin)

    @reviewers = RepositoryReviewer.where(repository: @repository).includes(:added_by).order(:email).to_a
    emails = @reviewers.map(&:email)
    @signed_in = User.where(email: emails).where.not(google_sub: nil)
      .pluck(:email, :last_authenticated_at).to_h
  end
end
