class CreateHonorVotes < ActiveRecord::Migration[8.1]
  def change
    create_enum :honor_vote_verdict, %w[respectful cringe deanon_attempt harassment consent_violation]

    create_table :honor_votes, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :sos_event, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.enum :verdict, enum_type: :honor_vote_verdict, null: false
      t.string :comment, limit: 280
      t.timestamps

      t.index %i[sos_event_id user_id], unique: true
      t.index %i[sos_event_id verdict]
    end
  end
end
