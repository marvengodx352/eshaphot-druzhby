class CreateSosEvents < ActiveRecord::Migration[8.1]
  def change
    create_enum :sos_event_status, %w[planned approached rejected success bailed]

    create_table :sos_events, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :crew, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :initiator, type: :uuid, null: false,
        foreign_key: { to_table: :users, on_delete: :cascade }
      t.enum :status, enum_type: :sos_event_status, default: "planned", null: false
      t.string :location_coarse, limit: 80, null: false
      t.string :memo, limit: 280
      t.string :alias_trait, limit: 64, null: false
      t.string :alias_location, limit: 64, null: false
      t.string :alias_codename, limit: 32, null: false
      t.jsonb :alias_data, default: {}, null: false
      t.datetime :occurred_at, null: false
      t.datetime :archived_at
      t.datetime :hidden_at
      t.timestamps

      t.index %i[crew_id occurred_at]
      t.index %i[crew_id archived_at]
      t.index :created_at
      t.check_constraint "jsonb_typeof(alias_data) = 'object'", name: "sos_events_alias_data_object"
    end
  end
end
