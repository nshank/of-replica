require "test_helper"

class UserGoogleIdentityTest < ActiveSupport::TestCase
  setup do
    enable_google_sign_in(domain: "example.org")
    seed "repositories/github_prototype"
    RepositoryReviewer.create!(repository: repositories.github_prototype, email: "ada@example.org")
  end

  test "admits a listed reviewer once and refreshes the profile on later sign-ins" do
    user = User.admit_google!(sub: "sub-ada", email: "Ada@example.org", name: "Ada", avatar_url: "https://x.example/a.png")
    assert user.google?
    assert_not user.github?
    assert_not user.local?
    assert_equal "ada", user.login

    again = User.admit_google!(sub: "sub-ada", email: "ada@example.org", name: "Ada Lovelace")
    assert_equal user.id, again.id
    assert_equal "Ada Lovelace", again.name
    assert again.session_allowed?
  end

  test "refuses unlisted, outside, and malformed identities" do
    assert_raises(User::RepositoryAccessDenied) { User.admit_google!(sub: "sub-eve", email: "eve@example.org") }
    assert_raises(User::AdmissionDenied) { User.admit_google!(sub: "sub-x", email: "ada@other.example") }
    assert_raises(User::AdmissionDenied) { User.admit_google!(sub: "", email: "ada@example.org") }
  end

  test "keeps one identity per person and picks a unique login" do
    users.octocat.update!(login: "ada")
    user = User.admit_google!(sub: "sub-ada", email: "ada@example.org")
    assert_equal "ada-2", user.login

    assert_not User.new(github_id: 9_999, google_sub: "both", email: "b@example.org", login: "both",
      last_authenticated_at: Time.current).valid?
    assert_raises(ActiveRecord::RecordInvalid) { user.update!(google_sub: "changed") }
  end

  test "Google reviewers are never Hub administrators or the local developer" do
    user = User.admit_google!(sub: "sub-ada", email: "ada@example.org")
    assert_not User.where(hub_admin: true).where.not(github_id: nil).exists?(user.id)
    assert_equal "none", repositories.github_prototype.authorization.permission_for(users.octocat.dup.tap { _1.github_id = nil })
  end
end
