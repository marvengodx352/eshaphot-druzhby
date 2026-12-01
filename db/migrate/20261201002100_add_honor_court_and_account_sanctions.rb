class AddHonorCourtAndAccountSanctions < ActiveRecord::Migration[8.1]
  def change
    add_column :sos_events, :honor_court_opened_at, :datetime
    add_column :sos_events, :ethics_vetoed_at, :datetime
    add_check_constraint :sos_events, "ethics_vetoed_at IS NULL OR (archived_at IS NOT NULL AND honor_court_opened_at IS NOT NULL)",
      name: "sos_events_veto_requires_archive"
    add_reference :reports, :honor_vote, type: :uuid, index: { unique: true }, foreign_key: { on_delete: :nullify }
    add_column :users, :session_version, :integer, default: 0, null: false

    create_enum :account_sanction_kind, %w[warning ban]

    create_table :account_sanctions, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.references :report, type: :uuid, index: false, foreign_key: { on_delete: :nullify }
      t.references :issued_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.references :reviewed_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.enum :kind, enum_type: :account_sanction_kind, null: false
      t.enum :reason, enum_type: :report_reason, null: false
      t.datetime :revoked_at
      t.datetime :appealed_at
      t.datetime :appeal_resolved_at
      t.boolean :appeal_overturned
      t.timestamps

      t.index %i[report_id kind], unique: true
      t.index :user_id, unique: true, where: "kind = 'ban' AND revoked_at IS NULL", name: "index_account_sanctions_on_active_bans"
      t.index :appealed_at, where: "appeal_resolved_at IS NULL", name: "index_account_sanctions_on_pending_appeals"
      t.check_constraint "(appeal_resolved_at IS NULL) = (appeal_overturned IS NULL) AND (appeal_resolved_at IS NULL OR appealed_at IS NOT NULL)",
        name: "account_sanctions_appeal_consistency"
    end

    reversible do |direction|
      direction.up do
        execute <<~SQL
          INSERT INTO account_sanctions (user_id, kind, reason, created_at, updated_at)
          SELECT id, 'ban', 'other', banned_at, banned_at FROM users WHERE banned_at IS NOT NULL
        SQL
        execute "UPDATE users SET session_version = 1 WHERE banned_at IS NOT NULL"
      end
    end
  end
end
