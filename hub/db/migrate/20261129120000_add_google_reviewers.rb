# Lets people without GitHub accounts review prototypes. A Google Workspace sign-in identifies
# them, and each repository's administrators list the email addresses allowed to read it.
class AddGoogleReviewers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :google_sub, :string
    add_column :users, :email, :string
    add_index :users, :google_sub, unique: true
    remove_index :users, name: "index_users_on_one_local_identity"
    add_index :users, "(github_id IS NULL AND google_sub IS NULL)",
      name: "index_users_on_one_local_identity",
      unique: true,
      where: "github_id IS NULL AND google_sub IS NULL"
    add_check_constraint :users, "github_id IS NULL OR google_sub IS NULL", name: "users_one_identity"
    add_check_constraint :users,
      "google_sub IS NULL OR (length(google_sub) BETWEEN 1 AND 255 AND email IS NOT NULL)",
      name: "users_google_identity"

    create_table :repository_reviewers do |t|
      t.references :repository, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :added_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :email, null: false
      t.timestamps
    end
    add_index :repository_reviewers, %i[repository_id email], unique: true
    add_index :repository_reviewers, :email
    add_check_constraint :repository_reviewers,
      "length(email) BETWEEN 3 AND 254 AND email = lower(email)",
      name: "repository_reviewers_email"
  end
end
