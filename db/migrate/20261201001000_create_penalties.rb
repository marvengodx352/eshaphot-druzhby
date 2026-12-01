class CreatePenalties < ActiveRecord::Migration[8.1]
  def change
    create_enum :penalty_status, %w[assigned completed waived]

    create_table :penalties, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :crew, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.references :sos_event, type: :uuid, foreign_key: { on_delete: :nullify }
      t.string :description, limit: 280, null: false
      t.enum :status, enum_type: :penalty_status, default: "assigned", null: false
      t.references :approved_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.datetime :approved_at
      t.datetime :accepted_at
      t.timestamps

      t.index %i[crew_id status]
    end
  end
end
