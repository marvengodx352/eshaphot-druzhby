class CreateCrewInvites < ActiveRecord::Migration[8.1]
  def change
    create_table :crew_invites, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :crew, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :issued_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.references :redeemed_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :token_digest, limit: 64, null: false
      t.datetime :expires_at, null: false
      t.datetime :redeemed_at
      t.datetime :revoked_at
      t.timestamps

      t.index :token_digest, unique: true
      t.index %i[crew_id created_at]
      t.check_constraint "redeemed_at IS NULL OR revoked_at IS NULL", name: "crew_invites_single_terminal_state"
      t.check_constraint "redeemed_by_id IS NULL OR redeemed_at IS NOT NULL", name: "crew_invites_redemption_timestamp"
    end
  end
end
