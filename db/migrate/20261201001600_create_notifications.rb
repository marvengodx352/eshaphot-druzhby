class CreateNotifications < ActiveRecord::Migration[8.1]
  def change
    create_enum :notification_kind, %w[weekly_draw bet_settled honor_court_started penalty_assigned report_resolved alias_renamed]

    create_table :notifications, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :user, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :notifiable, polymorphic: true, type: :uuid, null: false
      t.enum :kind, enum_type: :notification_kind, null: false
      t.datetime :read_at
      t.timestamps

      t.index %i[user_id read_at]
    end
  end
end
