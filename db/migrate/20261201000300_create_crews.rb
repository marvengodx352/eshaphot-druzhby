class CreateCrews < ActiveRecord::Migration[8.1]
  def change
    create_table :crews, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.string :name, limit: 80, null: false
      t.string :motto, limit: 160
      t.references :captain, type: :uuid, null: false,
        foreign_key: { to_table: :users, on_delete: :restrict }
      t.jsonb :settings, default: {}, null: false
      t.integer :max_members, default: 12, null: false
      t.timestamps

      t.check_constraint "max_members BETWEEN 1 AND 12", name: "crews_max_members_range"
      t.check_constraint "jsonb_typeof(settings) = 'object'", name: "crews_settings_object"
    end
  end
end
