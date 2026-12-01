class CreateBets < ActiveRecord::Migration[8.1]
  def change
    create_enum :bet_outcome, %w[will_approach will_be_rejected will_bail weather_smalltalk]

    create_table :bets, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :sos_event, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.enum :outcome, enum_type: :bet_outcome, null: false
      t.integer :amount, null: false
      t.datetime :settled_at
      t.integer :payout, default: 0, null: false
      t.timestamps

      t.index %i[sos_event_id user_id], unique: true
      t.index %i[sos_event_id settled_at]
      t.check_constraint "amount > 0", name: "bets_positive_amount"
      t.check_constraint "payout >= 0", name: "bets_nonnegative_payout"
      t.check_constraint "payout = 0 OR settled_at IS NOT NULL", name: "bets_payout_requires_settlement"
    end
  end
end
