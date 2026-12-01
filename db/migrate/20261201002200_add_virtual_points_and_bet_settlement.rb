class AddVirtualPointsAndBetSettlement < ActiveRecord::Migration[8.1]
  def change
    create_enum :point_entry_kind, %w[opening stake payout refund]
    create_enum :bet_settlement_kind, %w[won lost refunded]

    add_column :sos_events, :betting_closed_at, :datetime
    add_column :sos_events, :betting_result, :enum, enum_type: :bet_outcome
    add_check_constraint :sos_events, "betting_result IS NULL OR betting_closed_at IS NOT NULL",
      name: "sos_events_betting_result_requires_closure"

    add_column :bets, :funded_at, :datetime
    add_column :bets, :settlement_kind, :enum, enum_type: :bet_settlement_kind
    add_check_constraint :bets, "funded_at IS NULL OR amount <= 100", name: "bets_funded_stake_limit"
    add_check_constraint :bets, "(funded_at IS NULL AND settlement_kind IS NULL) OR (funded_at IS NOT NULL AND (settled_at IS NULL) = (settlement_kind IS NULL))",
      name: "bets_funded_settlement_consistency"
    add_index :bets, :sos_event_id, where: "funded_at IS NOT NULL AND settled_at IS NULL", name: "index_bets_on_unsettled_funded_events"

    create_table :point_accounts, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :user, type: :uuid, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.bigint :balance, default: 0, null: false
      t.timestamps

      t.check_constraint "balance >= 0", name: "point_accounts_nonnegative_balance"
    end

    create_table :point_entries, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :point_account, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :bet, type: :uuid, index: false, foreign_key: { on_delete: :nullify }
      t.enum :kind, enum_type: :point_entry_kind, null: false
      t.bigint :amount, null: false
      t.bigint :balance_after, null: false
      t.timestamps

      t.index %i[point_account_id created_at id]
      t.index :point_account_id, unique: true, where: "kind = 'opening'", name: "index_point_entries_on_opening_grants"
      t.index %i[bet_id kind], unique: true
      t.check_constraint "(kind = 'stake' AND amount < 0) OR (kind <> 'stake' AND amount > 0)", name: "point_entries_direction"
      t.check_constraint "balance_after >= 0", name: "point_entries_nonnegative_balance"
    end

    reversible do |direction|
      direction.up do
        execute <<~SQL
          INSERT INTO point_accounts (user_id, balance, created_at, updated_at)
          SELECT id, 100, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP FROM users WHERE discarded_at IS NULL
        SQL
        execute <<~SQL
          INSERT INTO point_entries (point_account_id, kind, amount, balance_after, created_at, updated_at)
          SELECT id, 'opening', 100, 100, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP FROM point_accounts
        SQL
        execute "UPDATE sos_events SET betting_closed_at = updated_at WHERE status <> 'planned'"
      end
    end
  end
end
