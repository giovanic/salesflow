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

ActiveRecord::Schema[8.1].define(version: 2026_12_12_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "citext"
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"
  enable_extension "pgcrypto"

  create_table "active_storage_attachments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.uuid "record_id", null: false
    t.uuid "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "activities", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "kind", null: false
    t.string "subject", null: false
    t.text "body"
    t.string "outcome"
    t.uuid "lead_id"
    t.uuid "contact_id"
    t.uuid "company_id"
    t.uuid "user_id"
    t.datetime "occurred_at", null: false
    t.datetime "due_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "cadence_step_run_id"
    t.index ["organization_id", "cadence_step_run_id"], name: "index_activities_on_organization_id_and_cadence_step_run_id", where: "(cadence_step_run_id IS NOT NULL)"
    t.index ["organization_id", "company_id", "occurred_at"], name: "idx_on_organization_id_company_id_occurred_at_fe7081076f"
    t.index ["organization_id", "completed_at", "user_id"], name: "index_activities_on_org_completed_tasks", where: "(((kind)::text = 'task'::text) AND (completed_at IS NOT NULL))"
    t.index ["organization_id", "contact_id", "occurred_at"], name: "idx_on_organization_id_contact_id_occurred_at_9d2c51cc47"
    t.index ["organization_id", "lead_id", "occurred_at"], name: "idx_on_organization_id_lead_id_occurred_at_e8f03d13bf"
    t.index ["organization_id", "occurred_at", "user_id"], name: "index_activities_on_org_occurred_user"
    t.index ["organization_id", "user_id", "due_at"], name: "index_activities_on_open_tasks", where: "(((kind)::text = 'task'::text) AND (completed_at IS NULL))"
    t.check_constraint "kind::text = ANY (ARRAY['note'::character varying::text, 'call'::character varying::text, 'email'::character varying::text, 'meeting'::character varying::text, 'whatsapp'::character varying::text, 'task'::character varying::text])", name: "activities_kind_check"
    t.check_constraint "lead_id IS NOT NULL OR contact_id IS NOT NULL OR company_id IS NOT NULL", name: "activities_subject_check"
  end

  create_table "ai_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "user_id"
    t.string "feature", null: false
    t.uuid "lead_id"
    t.uuid "conversation_id"
    t.uuid "meeting_id"
    t.uuid "cadence_id"
    t.jsonb "params", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.string "input_digest"
    t.jsonb "result"
    t.string "error_code"
    t.string "provider", null: false
    t.string "model", null: false
    t.integer "input_tokens", default: 0, null: false
    t.integer "output_tokens", default: 0, null: false
    t.integer "cache_read_tokens", default: 0, null: false
    t.bigint "cost_micros", default: 0, null: false
    t.bigint "reserved_micros", default: 0, null: false
    t.integer "latency_ms"
    t.uuid "reused_from_id"
    t.string "feedback"
    t.text "feedback_comment"
    t.datetime "feedback_at"
    t.datetime "applied_at"
    t.string "applied_action"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "cadence_id"], name: "index_ai_requests_on_organization_id_and_cadence_id", where: "(cadence_id IS NOT NULL)"
    t.index ["organization_id", "conversation_id"], name: "index_ai_requests_on_organization_id_and_conversation_id", where: "(conversation_id IS NOT NULL)"
    t.index ["organization_id", "created_at"], name: "index_ai_requests_on_organization_id_and_created_at"
    t.index ["organization_id", "id"], name: "index_ai_requests_on_organization_id_and_id", unique: true
    t.index ["organization_id", "lead_id"], name: "index_ai_requests_on_organization_id_and_lead_id", where: "(lead_id IS NOT NULL)"
    t.index ["organization_id", "meeting_id"], name: "index_ai_requests_on_organization_id_and_meeting_id", where: "(meeting_id IS NOT NULL)"
    t.index ["organization_id", "status", "created_at"], name: "index_ai_requests_open", where: "((status)::text = ANY (ARRAY[('pending'::character varying)::text, ('running'::character varying)::text]))"
    t.index ["organization_id", "user_id", "created_at"], name: "idx_on_organization_id_user_id_created_at_127685deec"
    t.index ["organization_id", "user_id", "feature", "input_digest", "created_at"], name: "index_ai_requests_reuse"
    t.check_constraint "cost_micros >= 0 AND reserved_micros >= 0", name: "ai_requests_costs_check"
    t.check_constraint "feature::text = ANY (ARRAY['lead_summary'::character varying::text, 'next_action'::character varying::text, 'qualification'::character varying::text, 'conversation_analysis'::character varying::text, 'reply_draft'::character varying::text, 'cadence_step_draft'::character varying::text, 'meeting_prep'::character varying::text, 'team_insights'::character varying::text])", name: "ai_requests_feature_check"
    t.check_constraint "feedback IS NULL OR (feedback::text = ANY (ARRAY['useful'::character varying::text, 'not_useful'::character varying::text]))", name: "ai_requests_feedback_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'running'::character varying::text, 'succeeded'::character varying::text, 'failed'::character varying::text, 'refused'::character varying::text])", name: "ai_requests_status_check"
  end

  create_table "audit_logs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id"
    t.uuid "actor_id"
    t.string "action", null: false
    t.string "auditable_type"
    t.uuid "auditable_id"
    t.jsonb "changeset", default: {}, null: false
    t.jsonb "metadata", default: {}, null: false
    t.string "ip_address"
    t.string "request_id"
    t.datetime "created_at", null: false
    t.index ["actor_id"], name: "index_audit_logs_on_actor_id"
    t.index ["auditable_type", "auditable_id"], name: "index_audit_logs_on_auditable_type_and_auditable_id"
    t.index ["organization_id", "created_at"], name: "index_audit_logs_on_organization_id_and_created_at"
  end

  create_table "cadence_enrollments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "campaign_id", null: false
    t.uuid "cadence_id", null: false
    t.uuid "lead_id", null: false
    t.uuid "contact_id"
    t.string "status", default: "active", null: false
    t.string "stop_reason"
    t.integer "current_position", default: 0, null: false
    t.datetime "next_run_at"
    t.uuid "enrolled_by_id"
    t.uuid "stopped_by_id"
    t.datetime "stopped_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "campaign_id", "lead_id"], name: "idx_on_organization_id_campaign_id_lead_id_bc3f52adb4", unique: true
    t.index ["organization_id", "contact_id"], name: "index_cadence_enrollments_on_organization_id_and_contact_id"
    t.index ["organization_id", "id"], name: "index_cadence_enrollments_on_organization_id_and_id", unique: true
    t.index ["organization_id", "lead_id"], name: "index_cadence_enrollments_one_running_per_lead", unique: true, where: "((status)::text = ANY (ARRAY[('active'::character varying)::text, ('paused'::character varying)::text]))"
    t.index ["status", "next_run_at"], name: "index_cadence_enrollments_on_status_and_next_run_at", where: "((status)::text = 'active'::text)"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'paused'::character varying::text, 'completed'::character varying::text, 'stopped'::character varying::text])", name: "cadence_enrollments_status_check"
    t.check_constraint "stop_reason IS NULL OR (stop_reason::text = ANY (ARRAY['replied'::character varying::text, 'meeting_booked'::character varying::text, 'lead_closed'::character varying::text, 'opted_out'::character varying::text, 'bounced'::character varying::text, 'manual'::character varying::text, 'campaign_finished'::character varying::text, 'contact_missing'::character varying::text, 'privacy'::character varying::text]))", name: "cadence_enrollments_stop_reason_check"
  end

  create_table "cadence_step_runs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "enrollment_id", null: false
    t.uuid "step_id", null: false
    t.string "status", null: false
    t.string "skip_reason"
    t.uuid "message_id"
    t.uuid "activity_id"
    t.datetime "ran_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["enrollment_id", "step_id"], name: "index_cadence_step_runs_on_enrollment_id_and_step_id", unique: true
    t.index ["organization_id", "id"], name: "index_cadence_step_runs_on_organization_id_and_id", unique: true
    t.check_constraint "status::text = ANY (ARRAY['done'::character varying::text, 'skipped'::character varying::text, 'failed'::character varying::text, 'waiting'::character varying::text])", name: "cadence_step_runs_status_check"
  end

  create_table "cadence_steps", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "cadence_id", null: false
    t.integer "position", null: false
    t.string "kind", null: false
    t.integer "wait_minutes", default: 0, null: false
    t.string "subject"
    t.text "body"
    t.string "template_name"
    t.string "template_language"
    t.jsonb "template_params", default: [], null: false
    t.boolean "reply_in_thread", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "id"], name: "index_cadence_steps_on_organization_id_and_id", unique: true
    t.check_constraint "kind::text = ANY (ARRAY['email'::character varying::text, 'whatsapp'::character varying::text, 'call'::character varying::text, 'task'::character varying::text])", name: "cadence_steps_kind_check"
    t.check_constraint "wait_minutes >= 0 AND wait_minutes <= 86400", name: "cadence_steps_wait_check"
    t.unique_constraint ["cadence_id", "position"], deferrable: :deferred, name: "cadence_steps_cadence_position_unique"
  end

  create_table "cadences", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "name", null: false
    t.text "description"
    t.string "status", default: "draft", null: false
    t.integer "send_days", default: [1, 2, 3, 4, 5], null: false, array: true
    t.integer "send_start_minute", default: 540, null: false
    t.integer "send_end_minute", default: 1080, null: false
    t.boolean "stop_on_meeting", default: true, null: false
    t.uuid "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "id"], name: "index_cadences_on_organization_id_and_id", unique: true
    t.index ["organization_id", "status"], name: "index_cadences_on_organization_id_and_status"
    t.check_constraint "send_start_minute >= 0 AND send_end_minute <= 1440 AND send_start_minute < send_end_minute", name: "cadences_send_window_check"
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying::text, 'active'::character varying::text, 'archived'::character varying::text])", name: "cadences_status_check"
  end

  create_table "campaigns", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "name", null: false
    t.text "description"
    t.uuid "cadence_id", null: false
    t.string "status", default: "draft", null: false
    t.uuid "owner_id"
    t.uuid "created_by_id"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "cadence_id"], name: "index_campaigns_on_organization_id_and_cadence_id"
    t.index ["organization_id", "id"], name: "index_campaigns_on_organization_id_and_id", unique: true
    t.index ["organization_id", "status"], name: "index_campaigns_on_organization_id_and_status"
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying::text, 'running'::character varying::text, 'paused'::character varying::text, 'finished'::character varying::text])", name: "campaigns_status_check"
  end

  create_table "channel_accounts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "channel", null: false
    t.string "provider", null: false
    t.string "name", null: false
    t.uuid "user_id"
    t.boolean "default", default: false, null: false
    t.string "status", default: "active", null: false
    t.string "status_message"
    t.integer "daily_limit", default: 200, null: false
    t.jsonb "settings", default: {}, null: false
    t.text "credentials"
    t.string "webhook_token", null: false
    t.string "verify_token", null: false
    t.bigint "imap_last_uid"
    t.datetime "last_checked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "imap_polled_at"
    t.index ["organization_id", "channel", "status"], name: "idx_on_organization_id_channel_status_53a32ad5ca"
    t.index ["organization_id", "channel", "user_id"], name: "index_channel_accounts_one_per_user_and_channel", unique: true, where: "(user_id IS NOT NULL)"
    t.index ["organization_id", "channel"], name: "index_channel_accounts_one_default_per_channel", unique: true, where: "\"default\""
    t.index ["organization_id", "id"], name: "index_channel_accounts_on_organization_id_and_id", unique: true
    t.index ["webhook_token"], name: "index_channel_accounts_on_webhook_token", unique: true
    t.check_constraint "channel::text = ANY (ARRAY['email'::character varying::text, 'whatsapp'::character varying::text])", name: "channel_accounts_channel_check"
    t.check_constraint "daily_limit >= 1 AND daily_limit <= 10000", name: "channel_accounts_daily_limit_check"
    t.check_constraint "provider::text = ANY (ARRAY['smtp_imap'::character varying::text, 'whatsapp_cloud'::character varying::text, 'sandbox'::character varying::text])", name: "channel_accounts_provider_check"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'error'::character varying::text, 'disabled'::character varying::text])", name: "channel_accounts_status_check"
  end

  create_table "companies", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "name", null: false
    t.string "legal_name"
    t.string "document"
    t.citext "domain"
    t.string "website"
    t.string "phone"
    t.string "segment"
    t.string "size"
    t.string "city"
    t.string "state"
    t.string "linkedin_url"
    t.text "description"
    t.string "source"
    t.uuid "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_companies_on_name_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["organization_id", "created_at"], name: "index_companies_on_organization_id_and_created_at"
    t.index ["organization_id", "document"], name: "index_companies_on_organization_id_and_document", unique: true, where: "(document IS NOT NULL)"
    t.index ["organization_id", "domain"], name: "index_companies_on_organization_id_and_domain", where: "(domain IS NOT NULL)"
    t.index ["organization_id", "id"], name: "index_companies_on_organization_id_and_id", unique: true
  end

  create_table "contact_consents", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "contact_id", null: false
    t.string "channel", null: false
    t.string "status", null: false
    t.string "source", null: false
    t.datetime "recorded_at", null: false
    t.uuid "recorded_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "contact_id", "channel"], name: "idx_on_organization_id_contact_id_channel_8b72ecff2a", unique: true
    t.index ["organization_id", "id"], name: "index_contact_consents_on_organization_id_and_id", unique: true
    t.check_constraint "channel::text = ANY (ARRAY['email'::character varying::text, 'whatsapp'::character varying::text, 'phone'::character varying::text])", name: "contact_consents_channel_check"
    t.check_constraint "status::text = ANY (ARRAY['opted_in'::character varying::text, 'opted_out'::character varying::text])", name: "contact_consents_status_check"
  end

  create_table "contacts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "company_id"
    t.string "name", null: false
    t.citext "email"
    t.string "phone"
    t.string "job_title"
    t.string "linkedin_url"
    t.text "notes"
    t.string "source"
    t.string "legal_basis", null: false
    t.uuid "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "phone_e164"
    t.datetime "anonymized_at"
    t.index ["name"], name: "index_contacts_on_name_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["organization_id", "company_id"], name: "index_contacts_on_organization_id_and_company_id"
    t.index ["organization_id", "created_at"], name: "index_contacts_on_organization_id_and_created_at"
    t.index ["organization_id", "email"], name: "index_contacts_on_organization_id_and_email", unique: true, where: "(email IS NOT NULL)"
    t.index ["organization_id", "id"], name: "index_contacts_on_organization_id_and_id", unique: true
    t.index ["organization_id", "phone_e164"], name: "index_contacts_on_organization_id_and_phone_e164", where: "(phone_e164 IS NOT NULL)"
    t.check_constraint "legal_basis::text = ANY (ARRAY['legitimate_interest'::character varying::text, 'consent'::character varying::text, 'contract'::character varying::text, 'legal_obligation'::character varying::text])", name: "contacts_legal_basis_check"
  end

  create_table "conversations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "contact_id", null: false
    t.uuid "lead_id"
    t.string "channel", null: false
    t.uuid "channel_account_id"
    t.string "status", default: "open", null: false
    t.string "subject"
    t.integer "unread_count", default: 0, null: false
    t.datetime "last_message_at"
    t.datetime "last_inbound_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "contact_id", "channel", "channel_account_id"], name: "index_conversations_one_per_contact_channel_account", unique: true
    t.index ["organization_id", "id"], name: "index_conversations_on_organization_id_and_id", unique: true
    t.index ["organization_id", "lead_id"], name: "index_conversations_on_organization_id_and_lead_id"
    t.index ["organization_id", "status", "last_message_at"], name: "idx_on_organization_id_status_last_message_at_c1925846ad"
    t.check_constraint "channel::text = ANY (ARRAY['email'::character varying::text, 'whatsapp'::character varying::text])", name: "conversations_channel_check"
    t.check_constraint "status::text = ANY (ARRAY['open'::character varying::text, 'closed'::character varying::text])", name: "conversations_status_check"
  end

  create_table "data_exports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "user_id"
    t.string "resource", null: false
    t.string "status", default: "queued", null: false
    t.jsonb "filters", default: {}, null: false
    t.integer "row_count"
    t.string "error_message"
    t.datetime "finished_at"
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "user_id", "created_at"], name: "idx_on_organization_id_user_id_created_at_5cdb0dfa68"
    t.check_constraint "resource::text = ANY (ARRAY['companies'::character varying::text, 'contacts'::character varying::text, 'leads'::character varying::text])", name: "data_exports_resource_check"
    t.check_constraint "status::text = ANY (ARRAY['queued'::character varying::text, 'processing'::character varying::text, 'completed'::character varying::text, 'failed'::character varying::text])", name: "data_exports_status_check"
  end

  create_table "data_imports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "user_id"
    t.string "kind", null: false
    t.string "status", default: "pending", null: false
    t.string "filename", null: false
    t.jsonb "headers", default: [], null: false
    t.jsonb "mapping", default: [], null: false
    t.jsonb "options", default: {}, null: false
    t.integer "total_rows", default: 0, null: false
    t.integer "processed_rows", default: 0, null: false
    t.integer "created_count", default: 0, null: false
    t.integer "updated_count", default: 0, null: false
    t.integer "skipped_count", default: 0, null: false
    t.integer "failed_count", default: 0, null: false
    t.jsonb "row_errors", default: [], null: false
    t.string "error_message"
    t.string "idempotency_key"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "created_at"], name: "index_data_imports_on_organization_id_and_created_at"
    t.index ["organization_id", "idempotency_key"], name: "index_data_imports_on_organization_id_and_idempotency_key", unique: true, where: "(idempotency_key IS NOT NULL)"
    t.check_constraint "kind::text = ANY (ARRAY['companies'::character varying::text, 'contacts'::character varying::text, 'leads'::character varying::text])", name: "data_imports_kind_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'queued'::character varying::text, 'processing'::character varying::text, 'completed'::character varying::text, 'failed'::character varying::text])", name: "data_imports_status_check"
  end

  create_table "goals", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "metric", null: false
    t.string "period", null: false
    t.date "starts_on", null: false
    t.integer "target", null: false
    t.uuid "user_id"
    t.uuid "team_id"
    t.uuid "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "organization_id, COALESCE(user_id, team_id), metric, period, starts_on", name: "index_goals_unique_target_metric_period", unique: true
    t.index ["organization_id", "id"], name: "index_goals_on_organization_id_and_id", unique: true
    t.index ["organization_id", "period", "starts_on"], name: "index_goals_on_organization_id_and_period_and_starts_on"
    t.check_constraint "(user_id IS NULL) <> (team_id IS NULL)", name: "goals_single_target_check"
    t.check_constraint "period::text = ANY (ARRAY['week'::character varying::text, 'month'::character varying::text])", name: "goals_period_check"
    t.check_constraint "target > 0", name: "goals_target_check"
  end

  create_table "history_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "subject_type", null: false
    t.uuid "subject_id", null: false
    t.string "action", null: false
    t.jsonb "changeset", default: {}, null: false
    t.jsonb "metadata", default: {}, null: false
    t.uuid "actor_id"
    t.datetime "created_at", null: false
    t.index ["organization_id", "action", "created_at"], name: "index_history_events_on_lead_action_created", where: "((subject_type)::text = 'Lead'::text)"
    t.index ["organization_id", "subject_type", "subject_id", "created_at"], name: "index_history_events_on_subject"
  end

  create_table "invitations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.citext "email"
    t.uuid "role_id", null: false
    t.uuid "invited_by_id"
    t.uuid "accepted_by_id"
    t.string "token_digest", null: false
    t.datetime "expires_at", null: false
    t.datetime "accepted_at"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["accepted_by_id"], name: "index_invitations_on_accepted_by_id"
    t.index ["invited_by_id"], name: "index_invitations_on_invited_by_id"
    t.index ["organization_id", "created_at"], name: "index_invitations_on_organization_id_and_created_at"
    t.index ["organization_id", "email"], name: "index_invitations_pending_unique", unique: true, where: "((accepted_at IS NULL) AND (revoked_at IS NULL))"
    t.index ["token_digest"], name: "index_invitations_on_token_digest", unique: true
  end

  create_table "leads", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "contact_id"
    t.uuid "company_id"
    t.uuid "pipeline_stage_id", null: false
    t.uuid "owner_id"
    t.string "source"
    t.decimal "estimated_value", precision: 14, scale: 2
    t.string "lost_reason"
    t.text "notes"
    t.datetime "stage_changed_at", null: false
    t.datetime "last_activity_at"
    t.uuid "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "company_id"], name: "index_leads_on_organization_id_and_company_id"
    t.index ["organization_id", "contact_id"], name: "index_leads_on_organization_id_and_contact_id"
    t.index ["organization_id", "created_at"], name: "index_leads_on_organization_id_and_created_at"
    t.index ["organization_id", "id"], name: "index_leads_on_organization_id_and_id", unique: true
    t.index ["organization_id", "owner_id"], name: "index_leads_on_organization_id_and_owner_id"
    t.index ["organization_id", "pipeline_stage_id", "stage_changed_at"], name: "idx_on_organization_id_pipeline_stage_id_stage_chan_3a20655298"
    t.check_constraint "contact_id IS NOT NULL OR company_id IS NOT NULL", name: "leads_subject_check"
    t.check_constraint "estimated_value IS NULL OR estimated_value >= 0::numeric", name: "leads_estimated_value_check"
  end

  create_table "meetings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "lead_id", null: false
    t.uuid "booked_by_id"
    t.uuid "assigned_to_id"
    t.datetime "scheduled_at", null: false
    t.integer "duration_minutes", default: 30, null: false
    t.string "location", limit: 500
    t.text "notes"
    t.string "status", default: "scheduled", null: false
    t.string "outcome"
    t.string "canceled_reason"
    t.datetime "status_changed_at"
    t.uuid "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lead_id"], name: "index_meetings_one_scheduled_per_lead", unique: true, where: "((status)::text = 'scheduled'::text)"
    t.index ["organization_id", "assigned_to_id", "scheduled_at"], name: "idx_on_organization_id_assigned_to_id_scheduled_at_871a334601"
    t.index ["organization_id", "booked_by_id", "scheduled_at"], name: "idx_on_organization_id_booked_by_id_scheduled_at_8ea9e410b1"
    t.index ["organization_id", "created_at"], name: "index_meetings_on_organization_id_and_created_at"
    t.index ["organization_id", "id"], name: "index_meetings_on_organization_id_and_id", unique: true
    t.index ["organization_id", "lead_id"], name: "index_meetings_on_organization_id_and_lead_id"
    t.index ["organization_id", "scheduled_at"], name: "index_meetings_on_organization_id_and_scheduled_at"
    t.check_constraint "duration_minutes >= 5 AND duration_minutes <= 480", name: "meetings_duration_check"
    t.check_constraint "status::text = ANY (ARRAY['scheduled'::character varying::text, 'held'::character varying::text, 'no_show'::character varying::text, 'canceled'::character varying::text])", name: "meetings_status_check"
  end

  create_table "memberships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "user_id", null: false
    t.uuid "role_id", null: false
    t.uuid "invited_by_id"
    t.string "status", default: "active", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["invited_by_id"], name: "index_memberships_on_invited_by_id"
    t.index ["organization_id", "role_id"], name: "index_memberships_on_organization_id_and_role_id"
    t.index ["organization_id", "user_id"], name: "index_memberships_on_organization_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_memberships_on_user_id"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'suspended'::character varying::text])", name: "memberships_status_check"
  end

  create_table "messages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "conversation_id", null: false
    t.uuid "contact_id", null: false
    t.uuid "lead_id"
    t.uuid "channel_account_id"
    t.uuid "step_run_id"
    t.uuid "sent_by_id"
    t.string "direction", null: false
    t.string "channel", null: false
    t.string "status", null: false
    t.string "idempotency_key"
    t.string "provider_message_id"
    t.string "email_message_id"
    t.string "in_reply_to"
    t.string "subject"
    t.text "body"
    t.string "template_name"
    t.string "template_language"
    t.jsonb "template_params", default: [], null: false
    t.string "to_address"
    t.string "from_address"
    t.integer "attempts", default: 0, null: false
    t.datetime "next_attempt_at"
    t.string "error_code"
    t.string "error_message", limit: 500
    t.datetime "sent_at"
    t.datetime "delivered_at"
    t.datetime "read_at"
    t.datetime "received_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "compliance_notice", default: false, null: false
    t.index ["channel_account_id", "provider_message_id"], name: "index_messages_on_channel_account_id_and_provider_message_id", unique: true, where: "(provider_message_id IS NOT NULL)"
    t.index ["channel_account_id", "sent_at"], name: "index_messages_on_channel_account_id_and_sent_at", where: "((direction)::text = 'outbound'::text)"
    t.index ["organization_id", "contact_id", "created_at"], name: "idx_on_organization_id_contact_id_created_at_97439576dc"
    t.index ["organization_id", "conversation_id", "created_at"], name: "idx_on_organization_id_conversation_id_created_at_cd36fa1d0a"
    t.index ["organization_id", "created_at", "status"], name: "index_messages_outbound_by_month", where: "((direction)::text = 'outbound'::text)"
    t.index ["organization_id", "email_message_id"], name: "index_messages_on_organization_id_and_email_message_id", where: "(email_message_id IS NOT NULL)"
    t.index ["organization_id", "id"], name: "index_messages_on_organization_id_and_id", unique: true
    t.index ["organization_id", "idempotency_key"], name: "index_messages_on_organization_id_and_idempotency_key", unique: true, where: "(idempotency_key IS NOT NULL)"
    t.index ["organization_id", "step_run_id"], name: "index_messages_on_organization_id_and_step_run_id", where: "(step_run_id IS NOT NULL)"
    t.index ["status", "next_attempt_at"], name: "index_messages_pending_delivery", where: "((status)::text = ANY (ARRAY[('queued'::character varying)::text, ('sending'::character varying)::text]))"
    t.check_constraint "channel::text = ANY (ARRAY['email'::character varying::text, 'whatsapp'::character varying::text])", name: "messages_channel_check"
    t.check_constraint "direction::text = ANY (ARRAY['outbound'::character varying::text, 'inbound'::character varying::text])", name: "messages_direction_check"
    t.check_constraint "status::text = ANY (ARRAY['queued'::character varying::text, 'sending'::character varying::text, 'sent'::character varying::text, 'delivered'::character varying::text, 'read'::character varying::text, 'failed'::character varying::text, 'bounced'::character varying::text, 'canceled'::character varying::text, 'received'::character varying::text])", name: "messages_status_check"
  end

  create_table "organizations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.string "status", default: "active", null: false
    t.string "document"
    t.string "segment"
    t.string "company_size"
    t.string "timezone", default: "America/Sao_Paulo", null: false
    t.string "locale", default: "pt-BR", null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "onboarding_completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "default_team_id"
    t.string "plan", default: "pilot", null: false
    t.index ["slug"], name: "index_organizations_on_slug", unique: true
    t.check_constraint "plan::text = ANY (ARRAY['pilot'::character varying, 'starter'::character varying, 'growth'::character varying, 'business'::character varying, 'enterprise'::character varying]::text[])", name: "organizations_plan_check"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'suspended'::character varying::text])", name: "organizations_status_check"
  end

  create_table "pipeline_stages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "name", null: false
    t.string "kind", default: "open", null: false
    t.string "color", default: "slate", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "organization_id, lower((name)::text)", name: "index_pipeline_stages_on_org_and_name", unique: true
    t.index ["organization_id", "id"], name: "index_pipeline_stages_on_organization_id_and_id", unique: true
    t.index ["organization_id", "position"], name: "index_pipeline_stages_on_organization_id_and_position"
    t.check_constraint "kind::text = ANY (ARRAY['open'::character varying::text, 'won'::character varying::text, 'lost'::character varying::text])", name: "pipeline_stages_kind_check"
  end

  create_table "privacy_incidents", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "title", null: false
    t.datetime "detected_at", null: false
    t.datetime "occurred_at"
    t.text "description", null: false
    t.string "data_categories", default: [], null: false, array: true
    t.integer "affected_subjects"
    t.string "risk_level", default: "low", null: false
    t.text "containment"
    t.string "status", default: "open", null: false
    t.datetime "anpd_notified_at"
    t.datetime "subjects_notified_at"
    t.date "notification_due_on", null: false
    t.datetime "closed_at"
    t.uuid "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "closed_at"], name: "index_privacy_incidents_on_organization_id_and_closed_at"
    t.index ["organization_id", "id"], name: "index_privacy_incidents_on_organization_id_and_id", unique: true
    t.index ["organization_id", "status", "detected_at"], name: "idx_on_organization_id_status_detected_at_130fd3d479"
    t.check_constraint "risk_level::text = ANY (ARRAY['low'::character varying::text, 'relevant'::character varying::text])", name: "privacy_incidents_risk_level_check"
    t.check_constraint "status::text = ANY (ARRAY['open'::character varying::text, 'contained'::character varying::text, 'closed'::character varying::text])", name: "privacy_incidents_status_check"
  end

  create_table "privacy_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "kind", null: false
    t.string "status", default: "open", null: false
    t.string "subject_name", null: false
    t.string "subject_email"
    t.string "subject_phone"
    t.datetime "received_at", null: false
    t.string "received_via", default: "email", null: false
    t.date "due_on", null: false
    t.datetime "identity_verified_at"
    t.uuid "identity_verified_by_id"
    t.uuid "contact_ids", default: [], null: false, array: true
    t.text "notes"
    t.text "response"
    t.text "rejection_reason"
    t.datetime "completed_at"
    t.uuid "completed_by_id"
    t.uuid "created_by_id"
    t.datetime "report_expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "completed_at"], name: "index_privacy_requests_on_organization_id_and_completed_at"
    t.index ["organization_id", "id"], name: "index_privacy_requests_on_organization_id_and_id", unique: true
    t.index ["organization_id", "kind"], name: "index_privacy_requests_on_organization_id_and_kind"
    t.index ["organization_id", "status", "due_on"], name: "idx_on_organization_id_status_due_on_1b7899ff91"
    t.check_constraint "kind::text = ANY (ARRAY['access'::character varying::text, 'information'::character varying::text, 'correction'::character varying::text, 'deletion'::character varying::text, 'opposition'::character varying::text])", name: "privacy_requests_kind_check"
    t.check_constraint "received_via::text = ANY (ARRAY['email'::character varying::text, 'phone'::character varying::text, 'form'::character varying::text, 'other'::character varying::text])", name: "privacy_requests_received_via_check"
    t.check_constraint "status::text = ANY (ARRAY['open'::character varying::text, 'in_progress'::character varying::text, 'completed'::character varying::text, 'rejected'::character varying::text])", name: "privacy_requests_status_check"
  end

  create_table "roles", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "key", null: false
    t.string "name", null: false
    t.string "description"
    t.string "permissions", default: [], null: false, array: true
    t.boolean "system", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "id"], name: "index_roles_on_organization_id_and_id", unique: true
    t.index ["organization_id", "key"], name: "index_roles_on_organization_id_and_key", unique: true
  end

  create_table "sessions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "current_organization_id"
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "last_active_at", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["current_organization_id"], name: "index_sessions_on_current_organization_id"
    t.index ["expires_at"], name: "index_sessions_on_expires_at"
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "suppressions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "channel", null: false
    t.string "address"
    t.string "reason", null: false
    t.uuid "source_message_id"
    t.uuid "created_by_id"
    t.string "notes", limit: 500
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "address_digest"
    t.index ["organization_id", "channel", "address"], name: "index_suppressions_on_organization_id_and_channel_and_address", unique: true
    t.index ["organization_id", "channel", "address_digest"], name: "index_suppressions_on_org_channel_address_digest", unique: true
    t.index ["organization_id", "created_at"], name: "index_suppressions_on_organization_id_and_created_at"
    t.index ["organization_id", "id"], name: "index_suppressions_on_organization_id_and_id", unique: true
    t.check_constraint "address IS NOT NULL OR address_digest IS NOT NULL", name: "suppressions_address_or_digest_check"
    t.check_constraint "channel::text = ANY (ARRAY['email'::character varying::text, 'whatsapp'::character varying::text, 'phone'::character varying::text])", name: "suppressions_channel_check"
    t.check_constraint "reason::text = ANY (ARRAY['unsubscribed'::character varying::text, 'bounced'::character varying::text, 'complained'::character varying::text, 'manual'::character varying::text, 'whatsapp_opt_out'::character varying::text, 'erasure'::character varying::text])", name: "suppressions_reason_check"
  end

  create_table "taggings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "tag_id", null: false
    t.string "taggable_type", null: false
    t.uuid "taggable_id", null: false
    t.datetime "created_at", null: false
    t.index ["organization_id", "taggable_type", "taggable_id"], name: "idx_on_organization_id_taggable_type_taggable_id_b663d79ef7"
    t.index ["tag_id", "taggable_type", "taggable_id"], name: "index_taggings_on_tag_id_and_taggable_type_and_taggable_id", unique: true
  end

  create_table "tags", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "name", null: false
    t.string "color", default: "slate", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "organization_id, lower((name)::text)", name: "index_tags_on_org_and_name", unique: true
    t.index ["organization_id", "id"], name: "index_tags_on_organization_id_and_id", unique: true
  end

  create_table "team_memberships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "team_id", null: false
    t.uuid "user_id", null: false
    t.boolean "receives_leads", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "id"], name: "index_team_memberships_on_organization_id_and_id", unique: true
    t.index ["organization_id", "team_id"], name: "index_team_memberships_on_organization_id_and_team_id"
    t.index ["organization_id", "user_id"], name: "index_team_memberships_on_organization_id_and_user_id", unique: true
  end

  create_table "teams", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "name", null: false
    t.text "description"
    t.uuid "manager_id"
    t.boolean "auto_assign", default: false, null: false
    t.uuid "last_assigned_user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "organization_id, lower((name)::text)", name: "index_teams_on_org_and_name", unique: true
    t.index ["organization_id", "id"], name: "index_teams_on_organization_id_and_id", unique: true
  end

  create_table "users", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.citext "email", null: false
    t.string "password_digest", null: false
    t.boolean "platform_admin", default: false, null: false
    t.string "locale", default: "pt-BR", null: false
    t.datetime "last_sign_in_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  create_table "webhook_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "channel_account_id", null: false
    t.string "provider", null: false
    t.string "external_id", null: false
    t.string "event_type", null: false
    t.jsonb "payload", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.integer "attempts", default: 0, null: false
    t.string "error_message", limit: 500
    t.datetime "received_at", null: false
    t.datetime "processed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["channel_account_id", "external_id"], name: "index_webhook_events_on_channel_account_id_and_external_id", unique: true
    t.index ["organization_id", "id"], name: "index_webhook_events_on_organization_id_and_id", unique: true
    t.index ["status", "updated_at"], name: "index_webhook_events_pending", where: "((status)::text = ANY (ARRAY[('pending'::character varying)::text, ('processing'::character varying)::text]))"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'processing'::character varying::text, 'processed'::character varying::text, 'failed'::character varying::text, 'ignored'::character varying::text])", name: "webhook_events_status_check"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "activities", "companies", column: ["organization_id", "company_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "activities", "contacts", column: ["organization_id", "contact_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "activities", "leads", column: ["organization_id", "lead_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "activities", "organizations", on_delete: :cascade
  add_foreign_key "activities", "users", on_delete: :nullify
  add_foreign_key "ai_requests", "ai_requests", column: ["organization_id", "reused_from_id"], primary_key: ["organization_id", "id"], on_delete: :nullify
  add_foreign_key "ai_requests", "cadences", column: ["organization_id", "cadence_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "ai_requests", "conversations", column: ["organization_id", "conversation_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "ai_requests", "leads", column: ["organization_id", "lead_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "ai_requests", "meetings", column: ["organization_id", "meeting_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "ai_requests", "organizations", on_delete: :cascade
  add_foreign_key "ai_requests", "users", on_delete: :nullify
  add_foreign_key "audit_logs", "organizations", on_delete: :cascade
  add_foreign_key "audit_logs", "users", column: "actor_id", on_delete: :nullify
  add_foreign_key "cadence_enrollments", "cadences", column: ["organization_id", "cadence_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "cadence_enrollments", "campaigns", column: ["organization_id", "campaign_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "cadence_enrollments", "contacts", column: ["organization_id", "contact_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "cadence_enrollments", "leads", column: ["organization_id", "lead_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "cadence_enrollments", "organizations", on_delete: :cascade
  add_foreign_key "cadence_enrollments", "users", column: "enrolled_by_id", on_delete: :nullify
  add_foreign_key "cadence_enrollments", "users", column: "stopped_by_id", on_delete: :nullify
  add_foreign_key "cadence_step_runs", "cadence_enrollments", column: ["organization_id", "enrollment_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "cadence_step_runs", "cadence_steps", column: ["organization_id", "step_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "cadence_step_runs", "organizations", on_delete: :cascade
  add_foreign_key "cadence_steps", "cadences", column: ["organization_id", "cadence_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "cadence_steps", "organizations", on_delete: :cascade
  add_foreign_key "cadences", "organizations", on_delete: :cascade
  add_foreign_key "cadences", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "campaigns", "cadences", column: ["organization_id", "cadence_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "campaigns", "organizations", on_delete: :cascade
  add_foreign_key "campaigns", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "campaigns", "users", column: "owner_id", on_delete: :nullify
  add_foreign_key "channel_accounts", "organizations", on_delete: :cascade
  add_foreign_key "channel_accounts", "users", on_delete: :nullify
  add_foreign_key "companies", "organizations", on_delete: :cascade
  add_foreign_key "companies", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "contact_consents", "contacts", column: ["organization_id", "contact_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "contact_consents", "organizations", on_delete: :cascade
  add_foreign_key "contact_consents", "users", column: "recorded_by_id", on_delete: :nullify
  add_foreign_key "contacts", "companies", column: ["organization_id", "company_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "contacts", "organizations", on_delete: :cascade
  add_foreign_key "contacts", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "conversations", "channel_accounts", column: ["organization_id", "channel_account_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "conversations", "contacts", column: ["organization_id", "contact_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "conversations", "leads", column: ["organization_id", "lead_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "conversations", "organizations", on_delete: :cascade
  add_foreign_key "data_exports", "organizations", on_delete: :cascade
  add_foreign_key "data_exports", "users", on_delete: :nullify
  add_foreign_key "data_imports", "organizations", on_delete: :cascade
  add_foreign_key "data_imports", "users", on_delete: :nullify
  add_foreign_key "goals", "organizations", on_delete: :cascade
  add_foreign_key "goals", "teams", column: ["organization_id", "team_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "goals", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "goals", "users", on_delete: :cascade
  add_foreign_key "history_events", "organizations", on_delete: :cascade
  add_foreign_key "history_events", "users", column: "actor_id", on_delete: :nullify
  add_foreign_key "invitations", "organizations", on_delete: :cascade
  add_foreign_key "invitations", "roles", column: ["organization_id", "role_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "invitations", "users", column: "accepted_by_id", on_delete: :nullify
  add_foreign_key "invitations", "users", column: "invited_by_id", on_delete: :nullify
  add_foreign_key "leads", "companies", column: ["organization_id", "company_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "leads", "contacts", column: ["organization_id", "contact_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "leads", "organizations", on_delete: :cascade
  add_foreign_key "leads", "pipeline_stages", column: ["organization_id", "pipeline_stage_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "leads", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "leads", "users", column: "owner_id", on_delete: :nullify
  add_foreign_key "meetings", "leads", column: ["organization_id", "lead_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "meetings", "organizations", on_delete: :cascade
  add_foreign_key "meetings", "users", column: "assigned_to_id", on_delete: :nullify
  add_foreign_key "meetings", "users", column: "booked_by_id", on_delete: :nullify
  add_foreign_key "meetings", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "memberships", "organizations", on_delete: :cascade
  add_foreign_key "memberships", "roles", column: ["organization_id", "role_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "memberships", "users", column: "invited_by_id", on_delete: :nullify
  add_foreign_key "memberships", "users", on_delete: :cascade
  add_foreign_key "messages", "channel_accounts", column: ["organization_id", "channel_account_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "messages", "contacts", column: ["organization_id", "contact_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "messages", "conversations", column: ["organization_id", "conversation_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "messages", "leads", column: ["organization_id", "lead_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "messages", "organizations", on_delete: :cascade
  add_foreign_key "messages", "users", column: "sent_by_id", on_delete: :nullify
  add_foreign_key "organizations", "teams", column: "default_team_id", on_delete: :nullify
  add_foreign_key "pipeline_stages", "organizations", on_delete: :cascade
  add_foreign_key "privacy_incidents", "organizations", on_delete: :cascade
  add_foreign_key "privacy_incidents", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "privacy_requests", "organizations", on_delete: :cascade
  add_foreign_key "privacy_requests", "users", column: "completed_by_id", on_delete: :nullify
  add_foreign_key "privacy_requests", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "privacy_requests", "users", column: "identity_verified_by_id", on_delete: :nullify
  add_foreign_key "roles", "organizations", on_delete: :cascade
  add_foreign_key "sessions", "organizations", column: "current_organization_id", on_delete: :nullify
  add_foreign_key "sessions", "users", on_delete: :cascade
  add_foreign_key "suppressions", "organizations", on_delete: :cascade
  add_foreign_key "suppressions", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "taggings", "organizations", on_delete: :cascade
  add_foreign_key "taggings", "tags", column: ["organization_id", "tag_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "tags", "organizations", on_delete: :cascade
  add_foreign_key "team_memberships", "organizations", on_delete: :cascade
  add_foreign_key "team_memberships", "teams", column: ["organization_id", "team_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "team_memberships", "users", on_delete: :cascade
  add_foreign_key "teams", "organizations", on_delete: :cascade
  add_foreign_key "teams", "users", column: "manager_id", on_delete: :nullify
  add_foreign_key "webhook_events", "channel_accounts", column: ["organization_id", "channel_account_id"], primary_key: ["organization_id", "id"], on_delete: :cascade
  add_foreign_key "webhook_events", "organizations", on_delete: :cascade
end
