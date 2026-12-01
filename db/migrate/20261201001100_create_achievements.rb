class CreateAchievements < ActiveRecord::Migration[8.1]
  def change
    create_table :achievements, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :crew, type: :uuid, foreign_key: { on_delete: :cascade }
      t.string :name, limit: 80, null: false
      t.string :description, limit: 280, null: false
      t.string :icon_key, limit: 64, null: false
      t.timestamps
    end
  end
end
