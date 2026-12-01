class CreateAuditLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :audit_logs, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :actor, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :action, limit: 64, null: false
      t.references :auditable, polymorphic: true, type: :uuid, null: false
      t.jsonb :change_data, default: {}, null: false
      t.inet :ip
      t.timestamps

      t.index :created_at
      t.check_constraint "jsonb_typeof(change_data) = 'object'", name: "audit_logs_change_data_object"
    end
  end
end
