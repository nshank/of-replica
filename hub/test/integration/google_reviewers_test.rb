require "test_helper"

class GoogleReviewersTest < ActionDispatch::IntegrationTest
  setup do
    host! "replica.localhost:19500"
    enable_google_sign_in(domain: "example.org")
    seed "repositories/github_prototype"
    @repository = repositories.github_prototype
    @prototype = prototypes.welcome
    @build = builds.welcome
    RepositoryReviewer.create!(repository: @repository, email: "ada@example.org", added_by: users.octocat)
    @comments_path = repository_prototype_review_comments_path(@repository.github_id, @prototype)
  end

  test "a listed reviewer signs in with Google and reads the repository without GitHub calls" do
    sign_in_with_google(email: "Ada@Example.org", sub: "google-ada")

    user = User.find_by!(google_sub: "google-ada")
    assert_redirected_to welcome_path
    assert_nil user.github_id
    assert_equal "ada@example.org", user.email
    assert_equal "ada", user.login
    assert_equal "read", @repository.authorization.permission_for(user, fresh: true)

    # The page still uses Hub's own GitHub App for workflow status, never the reviewer's identity.
    stub_github_installation_token
    stub_request(:get, "#{GITHUB_API_URL}/repos/github/prototype/contents/.github/workflows/replica.yml")
      .with(query: { "ref" => @repository.default_branch })
      .to_return(status: 404, body: JSON.generate(message: "Not Found"))
    get repository_path(@repository.route_id), headers: { "Accept" => "application/json" }
    assert_response :success
    assert_not_requested :get, %r{api\.github\.com/repos/.*/collaborators/}
  end

  test "a reviewer comments, replies, and reacts, and GitHub participants are still notified" do
    sign_in_with_google(email: "ada@example.org")
    reviewer = User.find_by!(email: "ada@example.org")
    owner_root = ReviewComment.create!(
      prototype: @prototype, build: @build, user: users.mona, body: "Owner note", anchor: anchor
    )

    post @comments_path,
      params: { review_comment: { build_number: @build.number, body: "Reviewer note", anchor: } },
      as: :json
    assert_response :created
    root = ReviewComment.find_by!(user: reviewer, root_id: nil)

    post "#{@comments_path}/#{owner_root.id}/replies", params: { review_comment: { body: "Agreed" } }, as: :json
    assert_response :created

    post "#{@comments_path}/#{owner_root.id}/reactions",
      params: { review_comment_reaction: { content: "+1", activity_version: owner_root.reload.activity_version } },
      as: :json
    assert_response :created

    assert Notification.where(recipient: GithubIdentity.where(github_id: users.mona.github_id)).exists?
    assert_equal 0, Notification.for_user(reviewer).count

    # A GitHub user reacting to the reviewer's comment must not fail on the missing GitHub identity.
    assert_nothing_raised do
      root.thread.add_reaction!(user: users.mona, content: "heart", activity_version: root.reload.activity_version)
    end
  end

  test "reviewers cannot reach write, admin, share-link, or canvas pairing actions" do
    sign_in_with_google(email: "ada@example.org")
    reviewer = User.find_by!(email: "ada@example.org")

    assert_not @prototype.share_links_manageable_by?(reviewer, repository_permission: "read")
    get repository_analytics_path(@repository.route_id), headers: { "Accept" => "application/json" }
    assert_response :not_found
    get repository_reviewers_path(@repository.route_id), headers: { "Accept" => "application/json" }
    assert_response :not_found
    post repository_reviewers_entries_path(@repository.route_id), params: { reviewer: { email: "eve@example.org" } }
    assert_response :not_found
    assert_not RepositoryReviewer.exists?(email: "eve@example.org")
    get canvas_pairing_path("ABCD-EFGH")
    assert_response :forbidden
  end

  test "removing a reviewer ends their repository access on the next request" do
    sign_in_with_google(email: "ada@example.org")
    RepositoryReviewer.where(email: "ada@example.org").delete_all

    get repository_path(@repository.route_id), headers: { "Accept" => "application/json" }
    assert_response :not_found
  end

  test "sign-in is refused for unlisted, outside, unverified, or replayed identities" do
    sign_in_with_google(email: "eve@example.org")
    assert_redirected_to root_path
    assert_equal I18n.t("authentication.reviewer_not_listed"), flash[:alert]
    assert_not User.exists?(email: "eve@example.org")

    RepositoryReviewer.insert!({ repository_id: @repository.id, email: "mallory@evil.example", created_at: Time.current,
      updated_at: Time.current })
    sign_in_with_google(email: "mallory@evil.example")
    assert_equal I18n.t("authentication.google_failure"), flash[:alert]

    sign_in_with_google(email: "ada@example.org", email_verified: false)
    assert_equal I18n.t("authentication.google_failure"), flash[:alert]

    sign_in_with_google(email: "ada@example.org", hd: "other.example")
    assert_equal I18n.t("authentication.google_failure"), flash[:alert]

    sign_in_with_google(email: "ada@example.org", aud: "someone-else")
    assert_equal I18n.t("authentication.google_failure"), flash[:alert]

    sign_in_with_google(email: "ada@example.org", nonce: "replayed")
    assert_equal I18n.t("authentication.google_failure"), flash[:alert]

    get google_authentication_callback_path, params: { code: "google-code", state: "forged" }
    assert_redirected_to root_path
    assert_equal I18n.t("authentication.google_failure"), flash[:alert]
    assert_not User.where.not(google_sub: nil).exists?
  end

  test "a token signed by another key is refused" do
    post google_authentication_path
    query = Rack::Utils.parse_query(URI(response.location).query)
    claims = google_claims(email: "ada@example.org", sub: "google-ada", nonce: query.fetch("nonce"))
    stub_google_tokens(claims, key: OpenSSL::PKey::RSA.generate(2048))
    get google_authentication_callback_path, params: { code: "google-code", state: query.fetch("state") }

    assert_redirected_to root_path
    assert_not User.exists?(google_sub: "google-ada")
  end

  test "turning Google sign-in off hides it and ends reviewer sessions" do
    sign_in_with_google(email: "ada@example.org")
    Rails.configuration.x.google_sign_in = {}

    get repository_path(@repository.route_id), headers: { "Accept" => "application/json" }
    assert_redirected_to root_path
    post google_authentication_path
    assert_response :not_found
  end

  test "the sign-in page offers Google only when it is configured" do
    get root_path, headers: { "Accept" => "application/json" }
    assert_equal google_authentication_path, JSON.parse(response.body).dig("data", "googleSignInPath")

    Rails.configuration.x.google_sign_in = {}
    get root_path, headers: { "Accept" => "application/json" }
    assert_nil JSON.parse(response.body).dig("data", "googleSignInPath")
  end

  private

  def anchor
    {
      "schemaVersion" => 1,
      "kind" => "element",
      "route" => { "pathname" => "/", "search" => "", "hash" => "" },
      "selector" => "#save",
      "accessibleName" => "Save",
      "tagName" => "button",
      "selectedText" => "",
      "rect" => { "x" => 20, "y" => 30, "width" => 100, "height" => 32 },
      "viewport" => { "width" => 1_280, "height" => 720, "scrollX" => 0, "scrollY" => 0 },
      "elementOffset" => { "x" => 0.5, "y" => 0.5 }
    }
  end
end
