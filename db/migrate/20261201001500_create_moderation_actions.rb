class CreateModerationActions < ActiveRecord::Migration[8.1]
  def change
    create_enum :moderation_action_type, %w[hide_event hide_message ban_user warn_user delete_data]

    create_table :moderation_actions, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :moderator, type: :uuid, null: false,
        foreign_key: { to_table: :users, on_delete: :restrict }
      t.enum :action_type, enum_type: :moderation_action_type, null: false
      t.references :target, polymorphic: true, type: :uuid, null: false
      t.string :notes, limit: 280
      t.timestamps

      t.index :created_at
    end
  end
end
