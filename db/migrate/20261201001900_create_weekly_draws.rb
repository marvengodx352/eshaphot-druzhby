class CreateWeeklyDraws < ActiveRecord::Migration[8.1]
  def change
    create_enum :weekly_draw_response, %w[accepted skipped]

    create_table :weekly_draws, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :crew, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.date :week_starts_on, null: false
      t.datetime :drawn_at
      t.references :selected_user, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.enum :response, enum_type: :weekly_draw_response
      t.datetime :responded_at
      t.timestamps

      t.index %i[crew_id week_starts_on], unique: true
      t.index :week_starts_on, where: "drawn_at IS NULL", name: "index_weekly_draws_on_pending_weeks"
      t.check_constraint "EXTRACT(ISODOW FROM week_starts_on) = 1", name: "weekly_draws_start_on_monday"
      t.check_constraint "selected_user_id IS NULL OR drawn_at IS NOT NULL", name: "weekly_draws_selection_requires_draw"
      t.check_constraint "(responded_at IS NULL) = (response IS NULL)", name: "weekly_draws_response_timestamp"
    end

    create_table :weekly_draw_entries, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :weekly_draw, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.timestamps

      t.index %i[weekly_draw_id user_id], unique: true
    end
  end
end
