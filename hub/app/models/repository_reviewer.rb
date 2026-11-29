# == Schema Information
#
# Table name: repository_reviewers
# Database name: primary
#
#  id            :integer          not null, primary key
#  email         :string           not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  added_by_id   :integer
#  repository_id :integer          not null
#
# Indexes
#
#  index_repository_reviewers_on_added_by_id              (added_by_id)
#  index_repository_reviewers_on_email                    (email)
#  index_repository_reviewers_on_repository_id_and_email  (repository_id,email) UNIQUE
#
# Foreign Keys
#
#  added_by_id    (added_by_id => users.id) ON DELETE => nullify
#  repository_id  (repository_id => repositories.id) ON DELETE => cascade
#
# Check Constraints
#
#  repository_reviewers_email  (length(email) BETWEEN 3 AND 254 AND email = lower(email))
#
# An email address that a repository's administrators allowed to review its prototypes after
# signing in with Google. A listed reviewer can read the repository in Hub, like GitHub Read.
class RepositoryReviewer < ApplicationRecord
  MAXIMUM_PER_REPOSITORY = 500

  belongs_to :repository
  belongs_to :added_by, class_name: "User", optional: true

  normalizes :email, with: -> { _1.to_s.strip.downcase }

  validates :email, presence: true, uniqueness: { scope: :repository_id }
  validate :email_is_in_allowed_domain, on: :create
  validate :repository_is_from_github, on: :create
  validate :repository_has_room, on: :create

  # Reports whether a Google-signed-in user is currently listed for this repository.
  def self.allows?(repository, user)
    return false if !GoogleSignIn.enabled? || !user.is_a?(User) || !user.google? || repository.local?

    email = GoogleSignIn.normalize_email(user.email)
    email.present? && where(repository_id: repository.id, email:).exists?
  end

  # Reports whether any active repository lists this address, which admits the reviewer to Hub.
  def self.listed?(email)
    normalized = GoogleSignIn.normalize_email(email)
    normalized.present? && joins(:repository).merge(Repository.active).where(email: normalized).exists?
  end

  private

  def email_is_in_allowed_domain
    return if GoogleSignIn.normalize_email(email).present?

    errors.add(:email, :outside_domain, domain: GoogleSignIn.allowed_domain.to_s)
  end

  def repository_is_from_github
    errors.add(:repository, :local) if repository&.local?
  end

  def repository_has_room
    return if repository.nil? || self.class.where(repository_id: repository.id).count < MAXIMUM_PER_REPOSITORY

    errors.add(:email, :too_many, count: MAXIMUM_PER_REPOSITORY)
  end
end
