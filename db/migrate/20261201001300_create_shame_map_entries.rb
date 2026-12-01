class CreateShameMapEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :shame_map_entries, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :crew, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.references :sos_event, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.decimal :lat, precision: 9, scale: 6, null: false
      t.decimal :lng, precision: 9, scale: 6, null: false
      t.string :caption, limit: 160
      t.timestamps

      t.check_constraint "lat BETWEEN -90 AND 90", name: "shame_map_entries_lat_range"
      t.check_constraint "lng BETWEEN -180 AND 180", name: "shame_map_entries_lng_range"
      t.check_constraint "mod(lat, 0.002) = 0 AND mod(lng, 0.002) = 0", name: "shame_map_entries_coarse_grid"
    end
  end
end
