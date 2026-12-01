class CreateSosEventParticipants < ActiveRecord::Migration[8.1]
  def change
    create_enum :sos_event_participant_role, %w[initiator bettor voter witness]

    create_table :sos_event_participants, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :sos_event, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.enum :role, enum_type: :sos_event_participant_role, null: false
      t.timestamps

      t.index %i[sos_event_id user_id role], unique: true
    end
  end
end
