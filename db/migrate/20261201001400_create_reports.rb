class CreateReports < ActiveRecord::Migration[8.1]
  def change
    create_enum :report_reason, %w[deanon harassment toxicity hidden_recording intimate_data other]
    create_enum :report_status, %w[open under_review resolved dismissed]

    create_table :reports, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :reporter, type: :uuid, null: false,
        foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :reportable, polymorphic: true, type: :uuid, null: false
      t.enum :reason, enum_type: :report_reason, null: false
      t.enum :status, enum_type: :report_status, default: "open", null: false
      t.references :resolved_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.datetime :resolved_at
      t.timestamps

      t.index %i[status created_at]
      t.check_constraint "reportable_type IN ('SosEvent', 'User', 'CrewMessage')", name: "reports_supported_target"
    end
  end
end
