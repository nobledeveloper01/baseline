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

ActiveRecord::Schema[8.1].define(version: 2026_12_22_192241) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "audit_events", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "actor_id"
    t.string "action", null: false
    t.string "subject_type", null: false
    t.bigint "subject_id", null: false
    t.jsonb "changeset", default: {}, null: false
    t.datetime "occurred_at", null: false
    t.bigint "sequence", null: false
    t.string "row_hash"
    t.string "previous_hash"
    t.index ["actor_id"], name: "index_audit_events_on_actor_id"
    t.index ["changeset"], name: "index_audit_events_on_changeset", using: :gin
    t.index ["subject_type", "subject_id"], name: "index_audit_events_on_subject_type_and_subject_id"
    t.index ["tenant_id", "occurred_at"], name: "index_audit_events_on_tenant_id_and_occurred_at"
    t.index ["tenant_id", "sequence"], name: "index_audit_events_on_tenant_id_and_sequence", unique: true
    t.index ["tenant_id"], name: "index_audit_events_on_tenant_id"
  end

  create_table "clause_adoptions", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "clause_id", null: false
    t.bigint "owner_id"
    t.string "status", default: "not_started", null: false
    t.text "notes"
    t.date "last_reviewed_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["clause_id"], name: "index_clause_adoptions_on_clause_id"
    t.index ["owner_id"], name: "index_clause_adoptions_on_owner_id"
    t.index ["tenant_id", "clause_id"], name: "index_clause_adoptions_on_tenant_id_and_clause_id", unique: true
    t.index ["tenant_id"], name: "index_clause_adoptions_on_tenant_id"
    t.check_constraint "status::text = ANY (ARRAY['not_started'::character varying::text, 'in_progress'::character varying::text, 'established'::character varying::text, 'verified'::character varying::text])", name: "clause_adoptions_status_valid"
  end

  create_table "clause_control_links", force: :cascade do |t|
    t.bigint "clause_id", null: false
    t.bigint "control_id", null: false
    t.string "relation", default: "supports", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["clause_id", "control_id"], name: "index_clause_control_links_on_clause_id_and_control_id", unique: true
    t.index ["clause_id"], name: "index_clause_control_links_on_clause_id"
    t.index ["control_id"], name: "index_clause_control_links_on_control_id"
    t.check_constraint "relation::text = ANY (ARRAY['satisfies'::character varying::text, 'supports'::character varying::text, 'evidences'::character varying::text])", name: "clause_control_links_relation_valid"
  end

  create_table "clauses", force: :cascade do |t|
    t.string "code", null: false
    t.string "parent_code"
    t.string "title", null: false
    t.integer "depth", default: 1, null: false
    t.integer "position", default: 0, null: false
    t.boolean "certifiable", default: true, null: false
    t.jsonb "guidance", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "no_control_link_reason"
    t.index ["code"], name: "index_clauses_on_code", unique: true
    t.index ["parent_code"], name: "index_clauses_on_parent_code"
  end

  create_table "collection_runs", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "connector_id", null: false
    t.string "status", null: false
    t.datetime "started_at", null: false
    t.datetime "finished_at"
    t.integer "evidence_touched", default: 0, null: false
    t.string "error_class"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["connector_id", "started_at"], name: "index_collection_runs_on_connector_id_and_started_at"
    t.index ["connector_id"], name: "index_collection_runs_on_connector_id"
    t.index ["tenant_id"], name: "index_collection_runs_on_tenant_id"
    t.check_constraint "status::text = ANY (ARRAY['running'::character varying::text, 'succeeded'::character varying::text, 'failed'::character varying::text, 'unconfigured'::character varying::text])", name: "collection_runs_status_valid"
  end

  create_table "connectors", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "name", null: false
    t.string "kind", null: false
    t.jsonb "config", default: {}, null: false
    t.integer "expected_interval_hours", default: 24, null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "last_success_at"
    t.datetime "last_attempt_at"
    t.string "last_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "name"], name: "index_connectors_on_tenant_id_and_name", unique: true
    t.index ["tenant_id"], name: "index_connectors_on_tenant_id"
    t.check_constraint "expected_interval_hours >= 1 AND expected_interval_hours <= 8760", name: "connectors_interval_range"
    t.check_constraint "kind::text = ANY (ARRAY['github_branch_protection'::character varying::text, 'github_org_security'::character varying::text, 'manual_upload'::character varying::text])", name: "connectors_kind_valid"
  end

  create_table "control_adoptions", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "control_id", null: false
    t.bigint "owner_id"
    t.string "status", default: "not_implemented", null: false
    t.text "implementation_note"
    t.date "last_reviewed_on"
    t.integer "review_interval_days", default: 365, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "applicable", default: true, null: false
    t.text "justification"
    t.index ["control_id"], name: "index_control_adoptions_on_control_id"
    t.index ["owner_id"], name: "index_control_adoptions_on_owner_id"
    t.index ["tenant_id", "control_id"], name: "index_control_adoptions_on_tenant_id_and_control_id", unique: true
    t.index ["tenant_id", "status"], name: "index_control_adoptions_on_tenant_id_and_status"
    t.index ["tenant_id"], name: "index_control_adoptions_on_tenant_id"
    t.check_constraint "applicable OR justification IS NOT NULL AND length(TRIM(BOTH FROM justification)) > 0", name: "excluded_controls_need_justification"
    t.check_constraint "status::text = ANY (ARRAY['not_implemented'::character varying::text, 'partial'::character varying::text, 'implemented'::character varying::text, 'not_applicable'::character varying::text])", name: "control_adoptions_status_valid"
  end

  create_table "control_mappings", force: :cascade do |t|
    t.bigint "source_control_id", null: false
    t.bigint "target_control_id", null: false
    t.string "relation", default: "equivalent", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["source_control_id", "target_control_id"], name: "idx_control_mappings_pair", unique: true
    t.index ["source_control_id"], name: "index_control_mappings_on_source_control_id"
    t.index ["target_control_id"], name: "index_control_mappings_on_target_control_id"
    t.check_constraint "relation::text = ANY (ARRAY['equivalent'::character varying::text, 'partial'::character varying::text, 'superset'::character varying::text, 'subset'::character varying::text])", name: "control_mappings_relation_valid"
    t.check_constraint "source_control_id <> target_control_id", name: "control_mappings_not_self"
  end

  create_table "controls", force: :cascade do |t|
    t.bigint "framework_id", null: false
    t.string "code", null: false
    t.string "title", null: false
    t.text "description"
    t.string "category"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "theme"
    t.text "purpose"
    t.jsonb "guidance", default: {}, null: false
    t.index ["category"], name: "index_controls_on_category"
    t.index ["framework_id", "code"], name: "index_controls_on_framework_id_and_code", unique: true
    t.index ["framework_id"], name: "index_controls_on_framework_id"
    t.index ["theme"], name: "index_controls_on_theme"
  end

  create_table "evidence_requirements", force: :cascade do |t|
    t.bigint "control_id", null: false
    t.string "artefact_type", null: false
    t.string "summary", null: false
    t.jsonb "must_show", default: [], null: false
    t.jsonb "rejection_reasons", default: [], null: false
    t.integer "validity_days", default: 365, null: false
    t.boolean "requires_approval", default: false, null: false
    t.boolean "requires_period", default: false, null: false
    t.boolean "requires_sample", default: false, null: false
    t.boolean "requires_source_system", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["control_id", "artefact_type"], name: "index_evidence_requirements_on_control_id_and_artefact_type", unique: true
    t.index ["control_id"], name: "index_evidence_requirements_on_control_id"
    t.check_constraint "validity_days >= 1 AND validity_days <= 3650", name: "evidence_requirements_validity_range"
  end

  create_table "evidences", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "control_adoption_id", null: false
    t.bigint "collected_by_id"
    t.string "title", null: false
    t.string "kind", default: "document", null: false
    t.string "storage_key"
    t.string "checksum"
    t.date "collected_on", null: false
    t.date "expires_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "source", default: "manual", null: false
    t.bigint "connector_id"
    t.datetime "last_verified_at"
    t.string "approved_by"
    t.date "approved_on"
    t.date "period_start"
    t.date "period_end"
    t.integer "population_size"
    t.integer "sample_size"
    t.string "source_system"
    t.index ["collected_by_id"], name: "index_evidences_on_collected_by_id"
    t.index ["connector_id"], name: "index_evidences_on_connector_id"
    t.index ["control_adoption_id"], name: "index_evidences_on_control_adoption_id"
    t.index ["expires_on"], name: "index_evidences_on_expires_on"
    t.index ["tenant_id", "control_adoption_id"], name: "index_evidences_on_tenant_id_and_control_adoption_id"
    t.index ["tenant_id"], name: "index_evidences_on_tenant_id"
    t.check_constraint "expires_on IS NULL OR expires_on >= collected_on", name: "evidences_expiry_after_collection"
    t.check_constraint "kind::text = ANY (ARRAY['document'::character varying::text, 'screenshot'::character varying::text, 'log_export'::character varying::text, 'attestation'::character varying::text, 'scan_report'::character varying::text, 'approved_policy'::character varying::text, 'procedure_document'::character varying::text, 'register_extract'::character varying::text, 'configuration_export'::character varying::text, 'log_sample'::character varying::text, 'access_review_record'::character varying::text, 'training_record'::character varying::text, 'test_result'::character varying::text, 'third_party_report'::character varying::text, 'signed_agreement'::character varying::text, 'disposal_certificate'::character varying::text, 'meeting_minutes'::character varying::text, 'ticket_export'::character varying::text])", name: "evidences_kind_valid"
    t.check_constraint "period_start IS NULL OR period_end IS NULL OR period_start <= period_end", name: "evidences_period_ordered"
    t.check_constraint "sample_size IS NULL OR population_size IS NULL OR sample_size <= population_size", name: "evidences_sample_within_population"
    t.check_constraint "source::text = 'manual'::text OR connector_id IS NOT NULL", name: "evidences_automated_has_connector"
    t.check_constraint "source::text = ANY (ARRAY['manual'::character varying::text, 'automated'::character varying::text])", name: "evidences_source_valid"
  end

  create_table "frameworks", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.string "version", null: false
    t.string "authority"
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code", "version"], name: "index_frameworks_on_code_and_version", unique: true
  end

  create_table "installations", force: :cascade do |t|
    t.string "instance_id", null: false
    t.text "licence_key"
    t.datetime "licence_entered_at"
    t.datetime "revoked_at"
    t.string "revocation_reason"
    t.datetime "last_heartbeat_at"
    t.string "last_heartbeat_status"
    t.string "last_heartbeat_detail"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["instance_id"], name: "index_installations_on_instance_id", unique: true
  end

  create_table "risk_controls", force: :cascade do |t|
    t.bigint "risk_id", null: false
    t.bigint "control_adoption_id", null: false
    t.string "contribution", default: "mitigating", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["control_adoption_id"], name: "index_risk_controls_on_control_adoption_id"
    t.index ["risk_id", "control_adoption_id"], name: "index_risk_controls_on_risk_id_and_control_adoption_id", unique: true
    t.index ["risk_id"], name: "index_risk_controls_on_risk_id"
    t.check_constraint "contribution::text = ANY (ARRAY['mitigating'::character varying::text, 'detective'::character varying::text, 'compensating'::character varying::text])", name: "risk_controls_contribution_valid"
  end

  create_table "risks", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "owner_id"
    t.string "reference", null: false
    t.string "title", null: false
    t.text "description"
    t.string "category"
    t.integer "inherent_likelihood", null: false
    t.integer "inherent_impact", null: false
    t.integer "residual_likelihood"
    t.integer "residual_impact"
    t.string "treatment", default: "mitigate", null: false
    t.string "status", default: "open", null: false
    t.date "review_due_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.virtual "inherent_score", type: :integer, as: "(inherent_likelihood * inherent_impact)", stored: true
    t.virtual "residual_score", type: :integer, as: "(residual_likelihood * residual_impact)", stored: true
    t.index ["inherent_score"], name: "index_risks_on_inherent_score"
    t.index ["owner_id"], name: "index_risks_on_owner_id"
    t.index ["tenant_id", "reference"], name: "index_risks_on_tenant_id_and_reference", unique: true
    t.index ["tenant_id", "status"], name: "index_risks_on_tenant_id_and_status"
    t.index ["tenant_id"], name: "index_risks_on_tenant_id"
    t.check_constraint "inherent_impact >= 1 AND inherent_impact <= 5", name: "risks_inherent_impact_range"
    t.check_constraint "inherent_likelihood >= 1 AND inherent_likelihood <= 5", name: "risks_inherent_likelihood_range"
    t.check_constraint "residual_impact IS NULL OR residual_impact >= 1 AND residual_impact <= 5", name: "risks_residual_impact_range"
    t.check_constraint "residual_likelihood IS NULL OR residual_likelihood >= 1 AND residual_likelihood <= 5", name: "risks_residual_likelihood_range"
    t.check_constraint "status::text = ANY (ARRAY['open'::character varying::text, 'treated'::character varying::text, 'accepted'::character varying::text, 'closed'::character varying::text])", name: "risks_status_valid"
    t.check_constraint "treatment::text = ANY (ARRAY['accept'::character varying::text, 'mitigate'::character varying::text, 'transfer'::character varying::text, 'avoid'::character varying::text])", name: "risks_treatment_valid"
  end

  create_table "tenants", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.string "industry"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "risk_counter", default: 0, null: false
    t.bigint "audit_sequence", default: 0, null: false
    t.index ["slug"], name: "index_tenants_on_slug", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "email", null: false
    t.string "name", null: false
    t.string "password_digest", null: false
    t.string "role", default: "contributor", null: false
    t.datetime "last_seen_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deactivated_at"
    t.datetime "password_changed_at"
    t.index ["tenant_id", "deactivated_at"], name: "index_users_on_tenant_id_and_deactivated_at"
    t.index ["tenant_id", "email"], name: "index_users_on_tenant_id_and_email", unique: true
    t.index ["tenant_id"], name: "index_users_on_tenant_id"
    t.check_constraint "role::text = ANY (ARRAY['admin'::character varying::text, 'contributor'::character varying::text, 'auditor'::character varying::text])", name: "users_role_valid"
  end

  add_foreign_key "audit_events", "tenants"
  add_foreign_key "audit_events", "users", column: "actor_id"
  add_foreign_key "clause_adoptions", "clauses"
  add_foreign_key "clause_adoptions", "tenants"
  add_foreign_key "clause_adoptions", "users", column: "owner_id"
  add_foreign_key "clause_control_links", "clauses"
  add_foreign_key "clause_control_links", "controls"
  add_foreign_key "collection_runs", "connectors"
  add_foreign_key "collection_runs", "tenants"
  add_foreign_key "connectors", "tenants"
  add_foreign_key "control_adoptions", "controls"
  add_foreign_key "control_adoptions", "tenants"
  add_foreign_key "control_adoptions", "users", column: "owner_id"
  add_foreign_key "control_mappings", "controls", column: "source_control_id"
  add_foreign_key "control_mappings", "controls", column: "target_control_id"
  add_foreign_key "controls", "frameworks"
  add_foreign_key "evidence_requirements", "controls"
  add_foreign_key "evidences", "connectors"
  add_foreign_key "evidences", "control_adoptions"
  add_foreign_key "evidences", "tenants"
  add_foreign_key "evidences", "users", column: "collected_by_id"
  add_foreign_key "risk_controls", "control_adoptions"
  add_foreign_key "risk_controls", "risks"
  add_foreign_key "risks", "tenants"
  add_foreign_key "risks", "users", column: "owner_id"
  add_foreign_key "users", "tenants"
end
