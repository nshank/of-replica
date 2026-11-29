require "test_helper"

class RepositoryReviewerTest < ActiveSupport::TestCase
  setup do
    enable_google_sign_in(domain: "example.org")
    seed "repositories/github_prototype"
    @repository = repositories.github_prototype
  end

  test "normalizes addresses and accepts only the allowed domain" do
    reviewer = RepositoryReviewer.create!(repository: @repository, email: "  Ada@EXAMPLE.org ")
    assert_equal "ada@example.org", reviewer.email

    outside = RepositoryReviewer.new(repository: @repository, email: "ada@example.org.evil.test")
    assert_not outside.valid?
    assert_not RepositoryReviewer.new(repository: @repository, email: "not-an-address").valid?
    assert_not RepositoryReviewer.new(repository: @repository, email: "a@b@example.org").valid?
    assert_not RepositoryReviewer.new(repository: @repository, email: "ada@example.org").valid?
  end

  test "allows only listed Google users while Google sign-in is configured" do
    RepositoryReviewer.create!(repository: @repository, email: "ada@example.org")
    ada = User.create!(google_sub: "sub-ada", email: "ada@example.org", login: "ada", last_authenticated_at: Time.current)
    eve = User.create!(google_sub: "sub-eve", email: "eve@example.org", login: "eve", last_authenticated_at: Time.current)

    assert RepositoryReviewer.allows?(@repository, ada)
    assert_not RepositoryReviewer.allows?(@repository, eve)
    assert_not RepositoryReviewer.allows?(@repository, users.octocat)
    assert RepositoryReviewer.listed?("ADA@example.org")

    Rails.configuration.x.google_sign_in = {}
    assert_not RepositoryReviewer.allows?(@repository, ada)
  end
end
