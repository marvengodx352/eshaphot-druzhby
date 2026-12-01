class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_enum :user_role, %w[user platform_admin]

    create_table :users, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.citext :email, null: false
      t.string :encrypted_password, null: false, default: ""
      t.string :reset_password_token
      t.datetime :reset_password_sent_at
      t.datetime :remember_created_at
      t.string :nickname, limit: 32, null: false
      t.string :avatar_key, limit: 64, null: false
      t.string :profile_status, limit: 120
      t.datetime :age_confirmed_at, null: false
      t.datetime :rules_accepted_at, null: false
      t.string :rules_version, limit: 32, null: false
      t.enum :role, enum_type: :user_role, default: "user", null: false
      t.datetime :banned_at
      t.datetime :discarded_at
      t.timestamps

      t.index :email, unique: true
      t.index :reset_password_token, unique: true
      t.index :discarded_at
    end
  end
end
