class CreateUserAchievements < ActiveRecord::Migration[8.1]
  def change
    create_table :user_achievements, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :user, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :achievement, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.datetime :awarded_at, null: false, default: -> { "CURRENT_TIMESTAMP" }
      t.datetime :renamed_at
      t.timestamps

      t.index %i[user_id achievement_id], unique: true
    end
  end
end
