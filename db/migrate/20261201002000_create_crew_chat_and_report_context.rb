class CreateCrewChatAndReportContext < ActiveRecord::Migration[8.1]
  def up
    create_table :crew_messages, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :crew, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.string :body, limit: 280, null: false
      t.timestamps

      t.index %i[crew_id created_at id]
      t.index :created_at
    end

    add_reference :reports, :crew, type: :uuid, index: false, foreign_key: { on_delete: :nullify }
    add_reference :reports, :subject, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
    add_column :reports, :appealed_at, :datetime
    add_column :reports, :appeal_resolved_at, :datetime
    add_column :reports, :appeal_overturned, :boolean
    add_index :reports, %i[crew_id status created_at]
    add_index :reports, %i[reportable_type reportable_id], where: "status <> 'dismissed'",
      name: "index_reports_on_blocking_targets"
    add_check_constraint :reports,
      "(appeal_resolved_at IS NULL) = (appeal_overturned IS NULL) AND (appeal_resolved_at IS NULL OR appealed_at IS NOT NULL)",
      name: "reports_appeal_resolution_consistency"

    execute <<~SQL
      UPDATE reports SET crew_id = sos_events.crew_id, subject_id = sos_events.initiator_id
      FROM sos_events WHERE reports.reportable_type = 'SosEvent' AND reports.reportable_id = sos_events.id
    SQL
    execute <<~SQL
      UPDATE reports SET subject_id = users.id
      FROM users WHERE reports.reportable_type = 'User' AND reports.reportable_id = users.id
    SQL
  end

  def down
    remove_check_constraint :reports, name: "reports_appeal_resolution_consistency"
    remove_index :reports, name: "index_reports_on_blocking_targets"
    remove_index :reports, %i[crew_id status created_at]
    remove_columns :reports, :appealed_at, :appeal_resolved_at, :appeal_overturned
    remove_reference :reports, :subject, foreign_key: { to_table: :users }
    remove_reference :reports, :crew, index: false, foreign_key: true
    drop_table :crew_messages
  end
end
