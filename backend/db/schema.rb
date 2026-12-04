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

ActiveRecord::Schema[8.1].define(version: 2026_12_04_130700) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "citext"
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pgcrypto"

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

  create_table "invitations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.citext "email", null: false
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
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying, 'suspended'::character varying]::text[])", name: "memberships_status_check"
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
    t.index ["slug"], name: "index_organizations_on_slug", unique: true
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying, 'suspended'::character varying]::text[])", name: "organizations_status_check"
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

  add_foreign_key "audit_logs", "organizations", on_delete: :cascade
  add_foreign_key "audit_logs", "users", column: "actor_id", on_delete: :nullify
  add_foreign_key "invitations", "organizations", on_delete: :cascade
  add_foreign_key "invitations", "roles", column: ["organization_id", "role_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "invitations", "users", column: "accepted_by_id", on_delete: :nullify
  add_foreign_key "invitations", "users", column: "invited_by_id", on_delete: :nullify
  add_foreign_key "memberships", "organizations", on_delete: :cascade
  add_foreign_key "memberships", "roles", column: ["organization_id", "role_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "memberships", "users", column: "invited_by_id", on_delete: :nullify
  add_foreign_key "memberships", "users", on_delete: :cascade
  add_foreign_key "roles", "organizations", on_delete: :cascade
  add_foreign_key "sessions", "organizations", column: "current_organization_id", on_delete: :nullify
  add_foreign_key "sessions", "users", on_delete: :cascade
end
