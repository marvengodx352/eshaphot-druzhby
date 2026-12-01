# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_01_002200) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "citext"
  enable_extension "pg_catalog.plpgsql"

  # Custom types defined in this database.
  # Note that some types may not work with other database engines. Be careful if changing database.
  create_enum "account_sanction_kind", ["warning", "ban"]
  create_enum "bet_outcome", ["will_approach", "will_be_rejected", "will_bail", "weather_smalltalk"]
  create_enum "bet_settlement_kind", ["won", "lost", "refunded"]
  create_enum "crew_membership_role", ["member", "moderator", "captain"]
  create_enum "dating_gender_preference", ["any", "women", "men", "non_binary_only", "prefer_not_to_say"]
  create_enum "honor_vote_verdict", ["respectful", "cringe", "deanon_attempt", "harassment", "consent_violation"]
  create_enum "moderation_action_type", ["hide_event", "hide_message", "ban_user", "warn_user", "delete_data"]
  create_enum "notification_kind", ["weekly_draw", "bet_settled", "honor_court_started", "penalty_assigned", "report_resolved", "alias_renamed"]
  create_enum "penalty_status", ["assigned", "completed", "waived"]
  create_enum "point_entry_kind", ["opening", "stake", "payout", "refund"]
  create_enum "report_reason", ["deanon", "harassment", "toxicity", "hidden_recording", "intimate_data", "other"]
  create_enum "report_status", ["open", "under_review", "resolved", "dismissed"]
  create_enum "sos_event_participant_role", ["initiator", "bettor", "voter", "witness"]
  create_enum "sos_event_status", ["planned", "approached", "rejected", "success", "bailed"]
  create_enum "user_role", ["user", "platform_admin"]
  create_enum "weekly_draw_response", ["accepted", "skipped"]

  create_table "account_sanctions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "report_id"
    t.uuid "issued_by_id"
    t.uuid "reviewed_by_id"
    t.enum "kind", null: false, enum_type: "account_sanction_kind"
    t.enum "reason", null: false, enum_type: "report_reason"
    t.datetime "revoked_at"
    t.datetime "appealed_at"
    t.datetime "appeal_resolved_at"
    t.boolean "appeal_overturned"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["appealed_at"], name: "index_account_sanctions_on_pending_appeals", where: "(appeal_resolved_at IS NULL)"
    t.index ["issued_by_id"], name: "index_account_sanctions_on_issued_by_id"
    t.index ["report_id", "kind"], name: "index_account_sanctions_on_report_id_and_kind", unique: true
    t.index ["reviewed_by_id"], name: "index_account_sanctions_on_reviewed_by_id"
    t.index ["user_id"], name: "index_account_sanctions_on_active_bans", unique: true, where: "((kind = 'ban'::account_sanction_kind) AND (revoked_at IS NULL))"
    t.index ["user_id"], name: "index_account_sanctions_on_user_id"
    t.check_constraint "(appeal_resolved_at IS NULL) = (appeal_overturned IS NULL) AND (appeal_resolved_at IS NULL OR appealed_at IS NOT NULL)", name: "account_sanctions_appeal_consistency"
  end

  create_table "achievements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "crew_id"
    t.string "name", limit: 80, null: false
    t.string "description", limit: 280, null: false
    t.string "icon_key", limit: 64, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["crew_id"], name: "index_achievements_on_crew_id"
  end

  create_table "audit_logs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "actor_id"
    t.string "action", limit: 64, null: false
    t.string "auditable_type", null: false
    t.uuid "auditable_id", null: false
    t.jsonb "change_data", default: {}, null: false
    t.inet "ip"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_id"], name: "index_audit_logs_on_actor_id"
    t.index ["auditable_type", "auditable_id"], name: "index_audit_logs_on_auditable"
    t.index ["created_at"], name: "index_audit_logs_on_created_at"
    t.check_constraint "jsonb_typeof(change_data) = 'object'::text", name: "audit_logs_change_data_object"
  end

  create_table "bets", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "sos_event_id", null: false
    t.uuid "user_id", null: false
    t.enum "outcome", null: false, enum_type: "bet_outcome"
    t.integer "amount", null: false
    t.datetime "settled_at"
    t.integer "payout", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "funded_at"
    t.enum "settlement_kind", enum_type: "bet_settlement_kind"
    t.index ["sos_event_id", "settled_at"], name: "index_bets_on_sos_event_id_and_settled_at"
    t.index ["sos_event_id", "user_id"], name: "index_bets_on_sos_event_id_and_user_id", unique: true
    t.index ["sos_event_id"], name: "index_bets_on_unsettled_funded_events", where: "((funded_at IS NOT NULL) AND (settled_at IS NULL))"
    t.index ["user_id"], name: "index_bets_on_user_id"
    t.check_constraint "amount > 0", name: "bets_positive_amount"
    t.check_constraint "funded_at IS NULL AND settlement_kind IS NULL OR funded_at IS NOT NULL AND (settled_at IS NULL) = (settlement_kind IS NULL)", name: "bets_funded_settlement_consistency"
    t.check_constraint "funded_at IS NULL OR amount <= 100", name: "bets_funded_stake_limit"
    t.check_constraint "payout = 0 OR settled_at IS NOT NULL", name: "bets_payout_requires_settlement"
    t.check_constraint "payout >= 0", name: "bets_nonnegative_payout"
  end

  create_table "crew_invites", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "crew_id", null: false
    t.uuid "issued_by_id"
    t.uuid "redeemed_by_id"
    t.string "token_digest", limit: 64, null: false
    t.datetime "expires_at", null: false
    t.datetime "redeemed_at"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["crew_id", "created_at"], name: "index_crew_invites_on_crew_id_and_created_at"
    t.index ["issued_by_id"], name: "index_crew_invites_on_issued_by_id"
    t.index ["redeemed_by_id"], name: "index_crew_invites_on_redeemed_by_id"
    t.index ["token_digest"], name: "index_crew_invites_on_token_digest", unique: true
    t.check_constraint "redeemed_at IS NULL OR revoked_at IS NULL", name: "crew_invites_single_terminal_state"
    t.check_constraint "redeemed_by_id IS NULL OR redeemed_at IS NOT NULL", name: "crew_invites_redemption_timestamp"
  end

  create_table "crew_memberships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "crew_id", null: false
    t.uuid "user_id", null: false
    t.enum "role", default: "member", null: false, enum_type: "crew_membership_role"
    t.datetime "joined_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["crew_id", "user_id"], name: "index_crew_memberships_on_crew_id_and_user_id", unique: true
    t.index ["crew_id"], name: "index_crew_memberships_on_captain", unique: true, where: "(role = 'captain'::crew_membership_role)"
    t.index ["user_id"], name: "index_crew_memberships_on_user_id"
  end

  create_table "crew_messages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "crew_id", null: false
    t.uuid "user_id", null: false
    t.string "body", limit: 280, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_crew_messages_on_created_at"
    t.index ["crew_id", "created_at", "id"], name: "index_crew_messages_on_crew_id_and_created_at_and_id"
    t.index ["user_id"], name: "index_crew_messages_on_user_id"
  end

  create_table "crews", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", limit: 80, null: false
    t.string "motto", limit: 160
    t.uuid "captain_id", null: false
    t.jsonb "settings", default: {}, null: false
    t.integer "max_members", default: 12, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["captain_id"], name: "index_crews_on_captain_id"
    t.check_constraint "jsonb_typeof(settings) = 'object'::text", name: "crews_settings_object"
    t.check_constraint "max_members >= 1 AND max_members <= 12", name: "crews_max_members_range"
  end

  create_table "dating_preferences", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.enum "gender_preference", default: "prefer_not_to_say", null: false, enum_type: "dating_gender_preference"
    t.boolean "visible_to_crew", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_dating_preferences_on_user_id", unique: true
  end

  create_table "honor_votes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "sos_event_id", null: false
    t.uuid "user_id", null: false
    t.enum "verdict", null: false, enum_type: "honor_vote_verdict"
    t.string "comment", limit: 280
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["sos_event_id", "user_id"], name: "index_honor_votes_on_sos_event_id_and_user_id", unique: true
    t.index ["sos_event_id", "verdict"], name: "index_honor_votes_on_sos_event_id_and_verdict"
    t.index ["user_id"], name: "index_honor_votes_on_user_id"
  end

  create_table "moderation_actions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "moderator_id", null: false
    t.enum "action_type", null: false, enum_type: "moderation_action_type"
    t.string "target_type", null: false
    t.uuid "target_id", null: false
    t.string "notes", limit: 280
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_moderation_actions_on_created_at"
    t.index ["moderator_id"], name: "index_moderation_actions_on_moderator_id"
    t.index ["target_type", "target_id"], name: "index_moderation_actions_on_target"
  end

  create_table "notifications", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "notifiable_type", null: false
    t.uuid "notifiable_id", null: false
    t.enum "kind", null: false, enum_type: "notification_kind"
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["notifiable_type", "notifiable_id"], name: "index_notifications_on_notifiable"
    t.index ["user_id", "read_at"], name: "index_notifications_on_user_id_and_read_at"
  end

  create_table "penalties", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "crew_id", null: false
    t.uuid "user_id", null: false
    t.uuid "sos_event_id"
    t.string "description", limit: 280, null: false
    t.enum "status", default: "assigned", null: false, enum_type: "penalty_status"
    t.uuid "approved_by_id"
    t.datetime "approved_at"
    t.datetime "accepted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["approved_by_id"], name: "index_penalties_on_approved_by_id"
    t.index ["crew_id", "status"], name: "index_penalties_on_crew_id_and_status"
    t.index ["sos_event_id"], name: "index_penalties_on_sos_event_id"
    t.index ["user_id"], name: "index_penalties_on_user_id"
  end

  create_table "point_accounts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.bigint "balance", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_point_accounts_on_user_id", unique: true
    t.check_constraint "balance >= 0", name: "point_accounts_nonnegative_balance"
  end

  create_table "point_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "point_account_id", null: false
    t.uuid "bet_id"
    t.enum "kind", null: false, enum_type: "point_entry_kind"
    t.bigint "amount", null: false
    t.bigint "balance_after", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["bet_id", "kind"], name: "index_point_entries_on_bet_id_and_kind", unique: true
    t.index ["point_account_id", "created_at", "id"], name: "index_point_entries_on_point_account_id_and_created_at_and_id"
    t.index ["point_account_id"], name: "index_point_entries_on_opening_grants", unique: true, where: "(kind = 'opening'::point_entry_kind)"
    t.check_constraint "balance_after >= 0", name: "point_entries_nonnegative_balance"
    t.check_constraint "kind = 'stake'::point_entry_kind AND amount < 0 OR kind <> 'stake'::point_entry_kind AND amount > 0", name: "point_entries_direction"
  end

  create_table "reports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "reporter_id", null: false
    t.string "reportable_type", null: false
    t.uuid "reportable_id", null: false
    t.enum "reason", null: false, enum_type: "report_reason"
    t.enum "status", default: "open", null: false, enum_type: "report_status"
    t.uuid "resolved_by_id"
    t.datetime "resolved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "crew_id"
    t.uuid "subject_id"
    t.datetime "appealed_at"
    t.datetime "appeal_resolved_at"
    t.boolean "appeal_overturned"
    t.uuid "honor_vote_id"
    t.index ["crew_id", "status", "created_at"], name: "index_reports_on_crew_id_and_status_and_created_at"
    t.index ["honor_vote_id"], name: "index_reports_on_honor_vote_id", unique: true
    t.index ["reportable_type", "reportable_id"], name: "index_reports_on_blocking_targets", where: "(status <> 'dismissed'::report_status)"
    t.index ["reportable_type", "reportable_id"], name: "index_reports_on_reportable"
    t.index ["reporter_id"], name: "index_reports_on_reporter_id"
    t.index ["resolved_by_id"], name: "index_reports_on_resolved_by_id"
    t.index ["status", "created_at"], name: "index_reports_on_status_and_created_at"
    t.index ["subject_id"], name: "index_reports_on_subject_id"
    t.check_constraint "(appeal_resolved_at IS NULL) = (appeal_overturned IS NULL) AND (appeal_resolved_at IS NULL OR appealed_at IS NOT NULL)", name: "reports_appeal_resolution_consistency"
    t.check_constraint "reportable_type::text = ANY (ARRAY['SosEvent'::character varying, 'User'::character varying, 'CrewMessage'::character varying]::text[])", name: "reports_supported_target"
  end

  create_table "shame_map_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "crew_id", null: false
    t.uuid "sos_event_id", null: false
    t.decimal "lat", precision: 9, scale: 6, null: false
    t.decimal "lng", precision: 9, scale: 6, null: false
    t.string "caption", limit: 160
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["crew_id"], name: "index_shame_map_entries_on_crew_id"
    t.index ["sos_event_id"], name: "index_shame_map_entries_on_sos_event_id"
    t.check_constraint "lat >= '-90'::integer::numeric AND lat <= 90::numeric", name: "shame_map_entries_lat_range"
    t.check_constraint "lng >= '-180'::integer::numeric AND lng <= 180::numeric", name: "shame_map_entries_lng_range"
    t.check_constraint "mod(lat, 0.002) = 0::numeric AND mod(lng, 0.002) = 0::numeric", name: "shame_map_entries_coarse_grid"
  end

  create_table "sos_event_participants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "sos_event_id", null: false
    t.uuid "user_id", null: false
    t.enum "role", null: false, enum_type: "sos_event_participant_role"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["sos_event_id", "user_id", "role"], name: "idx_on_sos_event_id_user_id_role_ba6a1ecc4d", unique: true
    t.index ["user_id"], name: "index_sos_event_participants_on_user_id"
  end

  create_table "sos_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "crew_id", null: false
    t.uuid "initiator_id", null: false
    t.enum "status", default: "planned", null: false, enum_type: "sos_event_status"
    t.string "location_coarse", limit: 80, null: false
    t.string "memo", limit: 280
    t.string "alias_trait", limit: 64, null: false
    t.string "alias_location", limit: 64, null: false
    t.string "alias_codename", limit: 32, null: false
    t.jsonb "alias_data", default: {}, null: false
    t.datetime "occurred_at", null: false
    t.datetime "archived_at"
    t.datetime "hidden_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "honor_court_opened_at"
    t.datetime "ethics_vetoed_at"
    t.datetime "betting_closed_at"
    t.enum "betting_result", enum_type: "bet_outcome"
    t.index ["created_at"], name: "index_sos_events_on_created_at"
    t.index ["crew_id", "archived_at"], name: "index_sos_events_on_crew_id_and_archived_at"
    t.index ["crew_id", "occurred_at"], name: "index_sos_events_on_crew_id_and_occurred_at"
    t.index ["initiator_id"], name: "index_sos_events_on_initiator_id"
    t.check_constraint "betting_result IS NULL OR betting_closed_at IS NOT NULL", name: "sos_events_betting_result_requires_closure"
    t.check_constraint "ethics_vetoed_at IS NULL OR archived_at IS NOT NULL AND honor_court_opened_at IS NOT NULL", name: "sos_events_veto_requires_archive"
    t.check_constraint "jsonb_typeof(alias_data) = 'object'::text", name: "sos_events_alias_data_object"
  end

  create_table "user_achievements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "achievement_id", null: false
    t.datetime "awarded_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.datetime "renamed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["achievement_id"], name: "index_user_achievements_on_achievement_id"
    t.index ["user_id", "achievement_id"], name: "index_user_achievements_on_user_id_and_achievement_id", unique: true
  end

  create_table "users", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.citext "email", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.string "nickname", limit: 32, null: false
    t.string "avatar_key", limit: 64, null: false
    t.string "profile_status", limit: 120
    t.datetime "age_confirmed_at", null: false
    t.datetime "rules_accepted_at", null: false
    t.string "rules_version", limit: 32, null: false
    t.enum "role", default: "user", null: false, enum_type: "user_role"
    t.datetime "banned_at"
    t.datetime "discarded_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "session_version", default: 0, null: false
    t.index ["discarded_at"], name: "index_users_on_discarded_at"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "weekly_draw_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "weekly_draw_id", null: false
    t.uuid "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_weekly_draw_entries_on_user_id"
    t.index ["weekly_draw_id", "user_id"], name: "index_weekly_draw_entries_on_weekly_draw_id_and_user_id", unique: true
  end

  create_table "weekly_draws", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "crew_id", null: false
    t.date "week_starts_on", null: false
    t.datetime "drawn_at"
    t.uuid "selected_user_id"
    t.enum "response", enum_type: "weekly_draw_response"
    t.datetime "responded_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["crew_id", "week_starts_on"], name: "index_weekly_draws_on_crew_id_and_week_starts_on", unique: true
    t.index ["selected_user_id"], name: "index_weekly_draws_on_selected_user_id"
    t.index ["week_starts_on"], name: "index_weekly_draws_on_pending_weeks", where: "(drawn_at IS NULL)"
    t.check_constraint "(responded_at IS NULL) = (response IS NULL)", name: "weekly_draws_response_timestamp"
    t.check_constraint "EXTRACT(isodow FROM week_starts_on) = 1::numeric", name: "weekly_draws_start_on_monday"
    t.check_constraint "selected_user_id IS NULL OR drawn_at IS NOT NULL", name: "weekly_draws_selection_requires_draw"
  end

  add_foreign_key "account_sanctions", "reports", on_delete: :nullify
  add_foreign_key "account_sanctions", "users", column: "issued_by_id", on_delete: :nullify
  add_foreign_key "account_sanctions", "users", column: "reviewed_by_id", on_delete: :nullify
  add_foreign_key "account_sanctions", "users", on_delete: :cascade
  add_foreign_key "achievements", "crews", on_delete: :cascade
  add_foreign_key "audit_logs", "users", column: "actor_id", on_delete: :nullify
  add_foreign_key "bets", "sos_events", on_delete: :cascade
  add_foreign_key "bets", "users", on_delete: :cascade
  add_foreign_key "crew_invites", "crews", on_delete: :cascade
  add_foreign_key "crew_invites", "users", column: "issued_by_id", on_delete: :nullify
  add_foreign_key "crew_invites", "users", column: "redeemed_by_id", on_delete: :nullify
  add_foreign_key "crew_memberships", "crews", on_delete: :cascade
  add_foreign_key "crew_memberships", "users", on_delete: :cascade
  add_foreign_key "crew_messages", "crews", on_delete: :cascade
  add_foreign_key "crew_messages", "users", on_delete: :cascade
  add_foreign_key "crews", "users", column: "captain_id", on_delete: :restrict
  add_foreign_key "dating_preferences", "users", on_delete: :cascade
  add_foreign_key "honor_votes", "sos_events", on_delete: :cascade
  add_foreign_key "honor_votes", "users", on_delete: :cascade
  add_foreign_key "moderation_actions", "users", column: "moderator_id", on_delete: :restrict
  add_foreign_key "notifications", "users", on_delete: :cascade
  add_foreign_key "penalties", "crews", on_delete: :cascade
  add_foreign_key "penalties", "sos_events", on_delete: :nullify
  add_foreign_key "penalties", "users", column: "approved_by_id", on_delete: :nullify
  add_foreign_key "penalties", "users", on_delete: :cascade
  add_foreign_key "point_accounts", "users", on_delete: :cascade
  add_foreign_key "point_entries", "bets", on_delete: :nullify
  add_foreign_key "point_entries", "point_accounts", on_delete: :cascade
  add_foreign_key "reports", "crews", on_delete: :nullify
  add_foreign_key "reports", "honor_votes", on_delete: :nullify
  add_foreign_key "reports", "users", column: "reporter_id", on_delete: :cascade
  add_foreign_key "reports", "users", column: "resolved_by_id", on_delete: :nullify
  add_foreign_key "reports", "users", column: "subject_id", on_delete: :nullify
  add_foreign_key "shame_map_entries", "crews", on_delete: :cascade
  add_foreign_key "shame_map_entries", "sos_events", on_delete: :cascade
  add_foreign_key "sos_event_participants", "sos_events", on_delete: :cascade
  add_foreign_key "sos_event_participants", "users", on_delete: :cascade
  add_foreign_key "sos_events", "crews", on_delete: :cascade
  add_foreign_key "sos_events", "users", column: "initiator_id", on_delete: :cascade
  add_foreign_key "user_achievements", "achievements", on_delete: :cascade
  add_foreign_key "user_achievements", "users", on_delete: :cascade
  add_foreign_key "weekly_draw_entries", "users", on_delete: :cascade
  add_foreign_key "weekly_draw_entries", "weekly_draws", on_delete: :cascade
  add_foreign_key "weekly_draws", "crews", on_delete: :cascade
  add_foreign_key "weekly_draws", "users", column: "selected_user_id", on_delete: :nullify
end
