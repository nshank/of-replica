require "test_helper"

class RepositoryReviewersTest < ActionDispatch::IntegrationTest
  setup do
    host! "replica.localhost:19500"
    enable_google_sign_in(domain: "example.org")
    github_app_configurations.create_installed
    @payload = repository_payload(2001, "github/prototype")
  end

  test "repository admins add and remove reviewers with audit records" do
    sign_in_as("admin")
    repository = Repository.find_by!(github_id: 2001)
    path = repository_reviewers_path(repository.route_id)

    get path, headers: { "Accept" => "application/json" }
    assert_response :success
    data = JSON.parse(response.body).fetch("data")
    assert_equal "reviewers", data.fetch("selectedSection")
    assert_equal path, data.fetch("reviewersPath")
    assert_equal true, data.fetch("enabled")
    assert_equal [], data.fetch("reviewers")

    post repository_reviewers_entries_path(repository.route_id), params: { reviewer: { email: " Ada@Example.org " } }
    assert_redirected_to path
    assert_nil flash[:alert]
    reviewer = RepositoryReviewer.find_by!(repository:, email: "ada@example.org")
    assert_equal User.find_by!(github_id: 1001), reviewer.added_by
    assert SecurityAuditEvent.exists?(action: "repository_reviewer.add", outcome: "succeeded", repository_id: repository.id)

    post repository_reviewers_entries_path(repository.route_id), params: { reviewer: { email: "eve@other.example" } }
    assert_redirected_to path
    assert_match "example.org", flash[:alert]
    assert_not RepositoryReviewer.exists?(email: "eve@other.example")

    post repository_reviewers_entries_path(repository.route_id), params: { reviewer: { email: "ada@example.org" } }
    assert_match "already", flash[:alert]

    delete repository_reviewers_entry_path(repository.route_id, reviewer)
    assert_redirected_to path
    assert_not RepositoryReviewer.exists?(reviewer.id)
    assert SecurityAuditEvent.exists?(action: "repository_reviewer.remove", outcome: "succeeded")
  end

  test "writers cannot see or change the reviewer list" do
    sign_in_as("push")
    repository = Repository.find_by!(github_id: 2001)

    get repository_reviewers_path(repository.route_id), headers: { "Accept" => "application/json" }
    assert_response :not_found
    post repository_reviewers_entries_path(repository.route_id), params: { reviewer: { email: "ada@example.org" } }
    assert_response :not_found
    assert_not RepositoryReviewer.exists?
  end

  test "the page explains how to turn Google sign-in on when it is off" do
    Rails.configuration.x.google_sign_in = {}
    sign_in_as("admin")
    repository = Repository.find_by!(github_id: 2001)

    get repository_reviewers_path(repository.route_id), headers: { "Accept" => "application/json" }
    assert_response :success
    assert_equal false, JSON.parse(response.body).dig("data", "enabled")
    assert_nil JSON.parse(response.body).dig("data", "reviewersPath")

    post repository_reviewers_entries_path(repository.route_id), params: { reviewer: { email: "ada@example.org" } }
    assert_equal I18n.t("repository_reviewers.disabled"), flash[:alert]
    assert_not RepositoryReviewer.exists?
  end

  private

  def sign_in_as(permission)
    stub_github_sign_in(repositories: [ @payload ], permissions: { 2001 => permission })
    sign_in_to_hub
  end
end
