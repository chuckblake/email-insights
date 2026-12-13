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

ActiveRecord::Schema[8.2].define(version: 2026_12_13_220000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "vector"

  create_table "accounts", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "subscription_expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "action_text_rich_texts", force: :cascade do |t|
    t.string "name", null: false
    t.text "body"
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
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

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "ai_calls", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "user_id"
    t.string "provider", null: false
    t.string "model", null: false
    t.string "purpose", null: false
    t.integer "input_tokens"
    t.integer "output_tokens"
    t.integer "latency_ms"
    t.bigint "cost_micro_usd"
    t.integer "status", default: 0, null: false
    t.string "error_class"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "created_at"], name: "index_ai_calls_on_account_id_and_created_at"
    t.index ["purpose"], name: "index_ai_calls_on_purpose"
    t.index ["user_id"], name: "index_ai_calls_on_user_id"
  end

  create_table "analysis_runs", force: :cascade do |t|
    t.bigint "weekly_review_id", null: false
    t.bigint "initiated_by_id", null: false
    t.integer "status", default: 0, null: false
    t.string "model", null: false
    t.jsonb "response_payload", default: {}, null: false
    t.text "error_message"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["initiated_by_id"], name: "index_analysis_runs_on_initiated_by_id"
    t.index ["weekly_review_id"], name: "index_analysis_runs_on_weekly_review_id"
  end

  create_table "app_demo_ai_responses", force: :cascade do |t|
    t.string "method_name", null: false
    t.string "prompt_label"
    t.text "prompt_text", null: false
    t.text "response_text"
    t.string "model"
    t.string "status", default: "pending"
    t.text "error_message"
    t.integer "duration_ms"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "app_demo_embeddings", force: :cascade do |t|
    t.text "content", null: false
    t.string "label"
    t.vector "embedding", limit: 1536
    t.string "model", default: "text-embedding-3-small"
    t.string "status", default: "pending"
    t.text "error_message"
    t.integer "duration_ms"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "app_demo_messages", force: :cascade do |t|
    t.text "content", null: false
    t.string "author", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "status", default: "active", null: false
  end

  create_table "beta_signups", force: :cascade do |t|
    t.string "email", null: false
    t.string "token", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "role_key"
    t.string "monthly_time_key"
    t.string "product_key"
    t.string "role_other"
    t.string "workaround_other"
    t.string "product_other"
    t.string "workaround_keys", default: [], array: true
    t.text "frustration"
    t.datetime "survey_completed_at"
    t.boolean "conversation_opt_in"
    t.index ["email"], name: "index_beta_signups_on_email", unique: true
    t.index ["token"], name: "index_beta_signups_on_token", unique: true
  end

  create_table "candidate_evidences", force: :cascade do |t|
    t.bigint "experiment_candidate_id", null: false
    t.bigint "evidence_item_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["evidence_item_id"], name: "index_candidate_evidences_on_evidence_item_id"
    t.index ["experiment_candidate_id", "evidence_item_id"], name: "index_candidate_evidence_uniqueness", unique: true
    t.index ["experiment_candidate_id"], name: "index_candidate_evidences_on_experiment_candidate_id"
  end

  create_table "candidate_revisions", force: :cascade do |t|
    t.bigint "weekly_review_id", null: false
    t.jsonb "revision_data", default: {}, null: false
    t.datetime "revised_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["weekly_review_id"], name: "index_candidate_revisions_on_weekly_review_id", unique: true
  end

  create_table "chats", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "ruby_llm_model_id", null: false
    t.bigint "user_id"
    t.boolean "cancelled", default: false, null: false
    t.string "claim_token"
    t.datetime "claimed_until"
    t.index ["claimed_until"], name: "index_chats_on_claimed_until", where: "(claim_token IS NOT NULL)"
    t.index ["ruby_llm_model_id"], name: "index_chats_on_ruby_llm_model_id"
    t.index ["user_id"], name: "index_chats_on_user_id"
  end

  create_table "competitor_programs", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.text "source_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "name"], name: "index_competitor_programs_on_account_id_and_name", unique: true
    t.index ["account_id"], name: "index_competitor_programs_on_account_id"
  end

  create_table "connected_services", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "provider", null: false
    t.string "uid", null: false
    t.json "data", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "uid"], name: "index_connected_services_on_provider_and_uid", unique: true
    t.index ["user_id"], name: "index_connected_services_on_user_id"
  end

  create_table "evidence_items", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "competitor_program_id", null: false
    t.string "source_url", null: false
    t.string "comparison_url"
    t.datetime "captured_at", null: false
    t.text "observation", null: false
    t.integer "collection_method", null: false
    t.date "retained_until"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "captured_at"], name: "index_evidence_items_on_account_id_and_captured_at"
    t.index ["account_id"], name: "index_evidence_items_on_account_id"
    t.index ["competitor_program_id"], name: "index_evidence_items_on_competitor_program_id"
  end

  create_table "experiment_briefs", force: :cascade do |t|
    t.bigint "weekly_review_id", null: false
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["weekly_review_id"], name: "index_experiment_briefs_on_weekly_review_id", unique: true
  end

  create_table "experiment_candidates", force: :cascade do |t|
    t.bigint "weekly_review_id", null: false
    t.bigint "analysis_run_id", null: false
    t.string "title", null: false
    t.string "lifecycle_stage", null: false
    t.text "observed", null: false
    t.text "inference", null: false
    t.text "alternative_explanation", null: false
    t.integer "confidence", null: false
    t.text "customer_relevance", null: false
    t.text "hypothesis", null: false
    t.string "audience", null: false
    t.text "trigger", null: false
    t.text "bounded_change", null: false
    t.jsonb "data", default: {}, null: false
    t.string "primary_metric", null: false
    t.string "duration_or_sample_rule", null: false
    t.text "kill_condition", null: false
    t.text "expected_effect", null: false
    t.integer "evidence_score", null: false
    t.integer "novelty_score", null: false
    t.integer "relevance_score", null: false
    t.boolean "durable_learning", default: false, null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["analysis_run_id"], name: "index_experiment_candidates_on_analysis_run_id"
    t.index ["weekly_review_id", "position"], name: "index_experiment_candidates_on_weekly_review_id_and_position", unique: true
    t.index ["weekly_review_id"], name: "index_experiment_candidates_on_weekly_review_id"
  end

  create_table "invite_codes", force: :cascade do |t|
    t.string "code", null: false
    t.string "label"
    t.datetime "expires_at"
    t.datetime "used_at"
    t.bigint "used_by_user_id"
    t.bigint "created_by_user_id", null: false
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_invite_codes_on_code", unique: true
    t.index ["created_by_user_id"], name: "index_invite_codes_on_created_by_user_id"
    t.index ["expires_at"], name: "index_invite_codes_on_expires_at"
    t.index ["used_at"], name: "index_invite_codes_on_used_at"
    t.index ["used_by_user_id"], name: "index_invite_codes_on_used_by_user_id"
  end

  create_table "journey_address_reservations", force: :cascade do |t|
    t.string "address_digest", null: false
    t.index ["address_digest"], name: "index_journey_address_reservations_on_address_digest", unique: true
  end

  create_table "journey_events", force: :cascade do |t|
    t.bigint "journey_profile_id", null: false
    t.string "kind", null: false
    t.string "subject", null: false
    t.text "body", default: "", null: false
    t.text "clean_html"
    t.datetime "occurred_at", null: false
    t.string "delivery_digest"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["delivery_digest"], name: "index_journey_events_on_delivery_digest", unique: true
    t.index ["journey_profile_id"], name: "index_journey_events_on_journey_profile_id"
  end

  create_table "journey_frames", force: :cascade do |t|
    t.bigint "journey_event_id", null: false
    t.binary "screenshot", null: false
    t.binary "thumbnail", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["journey_event_id"], name: "index_journey_frames_on_journey_event_id", unique: true
  end

  create_table "journey_profiles", force: :cascade do |t|
    t.bigint "journey_report_id", null: false
    t.string "label", null: false
    t.string "address_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["address_digest"], name: "index_journey_profiles_on_address_digest", unique: true
    t.index ["journey_report_id", "label"], name: "index_journey_profiles_on_journey_report_id_and_label", unique: true
    t.index ["journey_report_id"], name: "index_journey_profiles_on_journey_report_id"
  end

  create_table "journey_reports", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "brand", null: false
    t.string "slug", null: false
    t.date "week_of", null: false
    t.string "status", default: "collecting", null: false
    t.jsonb "edition", default: {}, null: false
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_journey_reports_on_account_id"
    t.index ["slug"], name: "index_journey_reports_on_slug", unique: true
    t.index ["week_of"], name: "index_journey_reports_on_week_of", unique: true, where: "(((status)::text <> 'withdrawn'::text) OR (published_at IS NOT NULL))"
  end

  create_table "messages", force: :cascade do |t|
    t.string "role", null: false
    t.text "content"
    t.jsonb "raw_content"
    t.text "thinking_text"
    t.text "thinking_signature"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "chat_id", null: false
    t.boolean "cache_until_here", default: false, null: false
    t.string "cache_ttl"
    t.string "phase"
    t.string "finish_reason"
    t.jsonb "citations"
    t.jsonb "server_tool_calls"
    t.jsonb "raw_reasoning"
    t.text "continuation"
    t.index ["chat_id"], name: "index_messages_on_chat_id"
    t.index ["role"], name: "index_messages_on_role"
  end

  create_table "payments", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "payer_id", null: false
    t.string "stripe_checkout_session_id"
    t.string "stripe_payment_intent_id"
    t.integer "amount_cents", null: false
    t.string "currency", default: "usd"
    t.string "status", default: "pending", null: false
    t.integer "access_months", null: false
    t.datetime "access_starts_at"
    t.datetime "access_ends_at"
    t.datetime "refunded_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "status"], name: "index_payments_on_account_id_and_status"
    t.index ["account_id"], name: "index_payments_on_account_id"
    t.index ["payer_id"], name: "index_payments_on_payer_id"
    t.index ["stripe_checkout_session_id"], name: "index_payments_on_stripe_checkout_session_id", unique: true
    t.index ["stripe_payment_intent_id"], name: "index_payments_on_stripe_payment_intent_id"
  end

  create_table "pilot_profiles", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "lifecycle_lead_email", null: false
    t.jsonb "data", default: {}, null: false
    t.integer "status", default: 0, null: false
    t.boolean "paid_or_budgeted", default: false, null: false
    t.boolean "asked_to_continue", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_pilot_profiles_on_account_id", unique: true
  end

  create_table "prompt_engine_eval_results", force: :cascade do |t|
    t.bigint "eval_run_id", null: false
    t.bigint "test_case_id", null: false
    t.text "actual_output"
    t.boolean "passed", default: false
    t.integer "execution_time_ms"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["eval_run_id"], name: "index_prompt_engine_eval_results_on_eval_run_id"
    t.index ["test_case_id"], name: "index_prompt_engine_eval_results_on_test_case_id"
  end

  create_table "prompt_engine_eval_runs", force: :cascade do |t|
    t.bigint "eval_set_id", null: false
    t.bigint "prompt_version_id", null: false
    t.integer "status", default: 0, null: false
    t.datetime "started_at"
    t.datetime "completed_at"
    t.integer "total_count", default: 0
    t.integer "passed_count", default: 0
    t.integer "failed_count", default: 0
    t.text "error_message"
    t.string "openai_run_id"
    t.string "openai_file_id"
    t.string "report_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["eval_set_id"], name: "index_prompt_engine_eval_runs_on_eval_set_id"
    t.index ["openai_run_id"], name: "index_prompt_engine_eval_runs_on_openai_run_id"
    t.index ["prompt_version_id"], name: "index_prompt_engine_eval_runs_on_prompt_version_id"
  end

  create_table "prompt_engine_eval_sets", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.bigint "prompt_id", null: false
    t.string "openai_eval_id"
    t.string "grader_type", default: "exact_match", null: false
    t.json "grader_config"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["grader_type"], name: "index_prompt_engine_eval_sets_on_grader_type"
    t.index ["openai_eval_id"], name: "index_prompt_engine_eval_sets_on_openai_eval_id"
    t.index ["prompt_id", "name"], name: "index_prompt_engine_eval_sets_on_prompt_id_and_name", unique: true
    t.index ["prompt_id"], name: "index_prompt_engine_eval_sets_on_prompt_id"
  end

  create_table "prompt_engine_parameters", force: :cascade do |t|
    t.bigint "prompt_id", null: false
    t.string "name", null: false
    t.text "description"
    t.string "parameter_type", default: "string", null: false
    t.boolean "required", default: true, null: false
    t.string "default_value"
    t.json "validation_rules"
    t.string "example_value"
    t.integer "position"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["position"], name: "index_prompt_engine_parameters_on_position"
    t.index ["prompt_id", "name"], name: "index_prompt_engine_parameters_on_prompt_id_and_name", unique: true
    t.index ["prompt_id"], name: "index_prompt_engine_parameters_on_prompt_id"
  end

  create_table "prompt_engine_playground_run_results", force: :cascade do |t|
    t.bigint "prompt_version_id", null: false
    t.string "provider", null: false
    t.string "model", null: false
    t.text "rendered_prompt", null: false
    t.text "system_message"
    t.text "parameters"
    t.text "response", null: false
    t.float "execution_time", null: false
    t.integer "token_count"
    t.float "temperature"
    t.integer "max_tokens"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_prompt_engine_playground_run_results_on_created_at"
    t.index ["prompt_version_id"], name: "idx_on_prompt_version_id_747dcd550d"
    t.index ["provider"], name: "index_prompt_engine_playground_run_results_on_provider"
  end

  create_table "prompt_engine_prompt_versions", force: :cascade do |t|
    t.bigint "prompt_id", null: false
    t.integer "version_number", null: false
    t.text "content", null: false
    t.text "system_message"
    t.string "model"
    t.float "temperature"
    t.integer "max_tokens"
    t.json "metadata"
    t.string "created_by"
    t.text "change_description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "json_mode", default: false, null: false
    t.boolean "active", default: false, null: false
    t.json "tools", default: [], null: false
    t.index ["active"], name: "index_prompt_engine_prompt_versions_on_active"
    t.index ["json_mode"], name: "index_prompt_engine_prompt_versions_on_json_mode"
    t.index ["prompt_id", "version_number"], name: "index_prompt_versions_on_prompt_and_version", unique: true
    t.index ["prompt_id"], name: "index_prompt_engine_prompt_versions_on_prompt_id"
    t.index ["version_number"], name: "index_prompt_engine_prompt_versions_on_version_number"
  end

  create_table "prompt_engine_prompts", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.text "content"
    t.text "system_message"
    t.string "model"
    t.float "temperature"
    t.integer "max_tokens"
    t.string "status"
    t.json "metadata"
    t.integer "versions_count", default: 0, null: false
    t.string "slug"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "json_mode", default: false, null: false
    t.json "tools", default: [], null: false
    t.index ["json_mode"], name: "index_prompt_engine_prompts_on_json_mode"
    t.index ["slug"], name: "index_prompt_engine_prompts_on_slug", unique: true
  end

  create_table "prompt_engine_settings", force: :cascade do |t|
    t.text "openai_api_key"
    t.text "anthropic_api_key"
    t.json "preferences"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "prompt_engine_test_cases", force: :cascade do |t|
    t.bigint "eval_set_id", null: false
    t.json "input_variables", null: false
    t.text "expected_output", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["eval_set_id"], name: "index_prompt_engine_test_cases_on_eval_set_id"
  end

  create_table "prompt_engine_workflow_runs", force: :cascade do |t|
    t.bigint "workflow_id", null: false
    t.text "initial_input"
    t.json "input_variables"
    t.json "results"
    t.integer "status", default: 0, null: false
    t.decimal "execution_time", precision: 8, scale: 3
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "title"
    t.index ["created_at"], name: "index_prompt_engine_workflow_runs_on_created_at"
    t.index ["status"], name: "index_prompt_engine_workflow_runs_on_status"
    t.index ["workflow_id"], name: "index_prompt_engine_workflow_runs_on_workflow_id"
  end

  create_table "prompt_engine_workflows", force: :cascade do |t|
    t.string "name", null: false
    t.json "steps", null: false
    t.json "conditions"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "pass_original_input", default: true, null: false
    t.index ["name"], name: "index_prompt_engine_workflows_on_name", unique: true
  end

  create_table "railspress_agent_bootstrap_keys", force: :cascade do |t|
    t.string "name", null: false
    t.string "global_uuid", null: false
    t.string "token_prefix", null: false
    t.string "token_digest", null: false
    t.text "secret_ciphertext", null: false
    t.datetime "expires_at", null: false
    t.datetime "used_at"
    t.string "used_ip"
    t.datetime "revoked_at"
    t.string "revoke_reason"
    t.bigint "exchanged_api_key_id"
    t.string "owner_type"
    t.bigint "owner_id"
    t.string "created_by_type"
    t.bigint "created_by_id"
    t.string "revoked_by_type"
    t.bigint "revoked_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_type", "created_by_id"], name: "idx_rp_agent_bootstrap_keys_created_by"
    t.index ["exchanged_api_key_id"], name: "index_railspress_agent_bootstrap_keys_on_exchanged_api_key_id"
    t.index ["global_uuid"], name: "index_railspress_agent_bootstrap_keys_on_global_uuid", unique: true
    t.index ["owner_type", "owner_id"], name: "idx_rp_agent_bootstrap_keys_owner"
    t.index ["revoked_by_type", "revoked_by_id"], name: "idx_rp_agent_bootstrap_keys_revoked_by"
    t.index ["token_digest"], name: "index_railspress_agent_bootstrap_keys_on_token_digest", unique: true
    t.index ["token_prefix"], name: "index_railspress_agent_bootstrap_keys_on_token_prefix"
  end

  create_table "railspress_api_keys", force: :cascade do |t|
    t.string "name", null: false
    t.string "global_uuid", null: false
    t.string "token_prefix", null: false
    t.string "token_digest", null: false
    t.text "secret_ciphertext", null: false
    t.datetime "expires_at"
    t.datetime "last_used_at"
    t.string "last_used_ip"
    t.datetime "revoked_at"
    t.string "revoke_reason"
    t.integer "rotated_from_id"
    t.string "owner_type"
    t.bigint "owner_id"
    t.string "created_by_type"
    t.bigint "created_by_id"
    t.string "rotated_by_type"
    t.bigint "rotated_by_id"
    t.string "revoked_by_type"
    t.bigint "revoked_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_type", "created_by_id"], name: "index_railspress_api_keys_on_created_by_type_and_created_by_id"
    t.index ["global_uuid"], name: "index_railspress_api_keys_on_global_uuid", unique: true
    t.index ["owner_type", "owner_id"], name: "index_railspress_api_keys_on_owner_type_and_owner_id"
    t.index ["revoked_by_type", "revoked_by_id"], name: "index_railspress_api_keys_on_revoked_by_type_and_revoked_by_id"
    t.index ["rotated_by_type", "rotated_by_id"], name: "index_railspress_api_keys_on_rotated_by_type_and_rotated_by_id"
    t.index ["rotated_from_id"], name: "index_railspress_api_keys_on_rotated_from_id"
    t.index ["token_digest"], name: "index_railspress_api_keys_on_token_digest", unique: true
    t.index ["token_prefix"], name: "index_railspress_api_keys_on_token_prefix"
  end

  create_table "railspress_categories", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_railspress_categories_on_name", unique: true
    t.index ["slug"], name: "index_railspress_categories_on_slug", unique: true
  end

  create_table "railspress_content_element_versions", force: :cascade do |t|
    t.bigint "content_element_id", null: false
    t.bigint "author_id"
    t.text "text_content"
    t.integer "version_number", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_railspress_content_element_versions_on_author_id"
    t.index ["content_element_id", "version_number"], name: "idx_content_element_versions_unique", unique: true
    t.index ["content_element_id"], name: "idx_on_content_element_id_c4c667c695"
  end

  create_table "railspress_content_elements", force: :cascade do |t|
    t.string "name", null: false
    t.integer "content_type", default: 0, null: false
    t.text "text_content"
    t.bigint "content_group_id", null: false
    t.bigint "author_id"
    t.integer "position"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "image_hint"
    t.boolean "required", default: false, null: false
    t.index ["author_id"], name: "index_railspress_content_elements_on_author_id"
    t.index ["content_group_id", "name"], name: "idx_content_elements_unique_name_per_group", unique: true, where: "(deleted_at IS NULL)"
    t.index ["content_group_id"], name: "index_railspress_content_elements_on_content_group_id"
    t.index ["content_type"], name: "index_railspress_content_elements_on_content_type"
    t.index ["deleted_at"], name: "index_railspress_content_elements_on_deleted_at"
  end

  create_table "railspress_content_groups", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.bigint "author_id"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_railspress_content_groups_on_author_id"
    t.index ["deleted_at"], name: "index_railspress_content_groups_on_deleted_at"
    t.index ["name"], name: "index_railspress_content_groups_on_name", unique: true
  end

  create_table "railspress_exports", force: :cascade do |t|
    t.string "export_type", null: false
    t.string "filename"
    t.string "status", default: "pending", null: false
    t.integer "total_count", default: 0
    t.integer "success_count", default: 0
    t.integer "error_count", default: 0
    t.text "error_messages"
    t.bigint "user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["export_type"], name: "index_railspress_exports_on_export_type"
    t.index ["status"], name: "index_railspress_exports_on_status"
    t.index ["user_id"], name: "index_railspress_exports_on_user_id"
  end

  create_table "railspress_focal_points", force: :cascade do |t|
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.string "attachment_name", null: false
    t.decimal "focal_x", precision: 5, scale: 4, default: "0.5", null: false
    t.decimal "focal_y", precision: 5, scale: 4, default: "0.5", null: false
    t.json "overrides", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "attachment_name"], name: "idx_focal_points_record_attachment", unique: true
  end

  create_table "railspress_imports", force: :cascade do |t|
    t.string "import_type", null: false
    t.string "filename"
    t.string "content_type"
    t.string "status", default: "pending", null: false
    t.integer "total_count", default: 0
    t.integer "success_count", default: 0
    t.integer "error_count", default: 0
    t.text "error_messages"
    t.bigint "user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["import_type"], name: "index_railspress_imports_on_import_type"
    t.index ["status"], name: "index_railspress_imports_on_status"
    t.index ["user_id"], name: "index_railspress_imports_on_user_id"
  end

  create_table "railspress_posts", force: :cascade do |t|
    t.string "title", null: false
    t.string "slug", null: false
    t.bigint "category_id"
    t.bigint "author_id"
    t.integer "status", default: 0, null: false
    t.datetime "published_at"
    t.string "meta_title"
    t.text "meta_description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "reading_time"
    t.index ["author_id"], name: "index_railspress_posts_on_author_id"
    t.index ["category_id"], name: "index_railspress_posts_on_category_id"
    t.index ["published_at"], name: "index_railspress_posts_on_published_at"
    t.index ["slug"], name: "index_railspress_posts_on_slug", unique: true
    t.index ["status"], name: "index_railspress_posts_on_status"
  end

  create_table "railspress_taggings", force: :cascade do |t|
    t.bigint "tag_id", null: false
    t.string "taggable_type", null: false
    t.bigint "taggable_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tag_id", "taggable_type", "taggable_id"], name: "index_taggings_unique", unique: true
    t.index ["tag_id"], name: "index_railspress_taggings_on_tag_id"
    t.index ["taggable_type", "taggable_id"], name: "index_railspress_taggings_on_taggable"
    t.index ["taggable_type", "taggable_id"], name: "index_taggings_on_taggable"
  end

  create_table "railspress_tags", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_railspress_tags_on_name", unique: true
    t.index ["slug"], name: "index_railspress_tags_on_slug", unique: true
  end

  create_table "recommendation_decisions", force: :cascade do |t|
    t.bigint "weekly_review_id", null: false
    t.integer "sequence", null: false
    t.integer "action", null: false
    t.text "feedback"
    t.integer "pass_reason"
    t.integer "review_seconds", null: false
    t.boolean "judged_new_or_reframed", default: false, null: false
    t.datetime "decided_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["weekly_review_id", "sequence"], name: "idx_on_weekly_review_id_sequence_8a9f27e811", unique: true
    t.index ["weekly_review_id"], name: "index_recommendation_decisions_on_weekly_review_id"
  end

  create_table "recommendation_deliveries", force: :cascade do |t|
    t.bigint "weekly_review_id", null: false
    t.integer "sequence", null: false
    t.string "recipient", null: false
    t.datetime "enqueued_at", null: false
    t.bigint "enqueued_by_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["enqueued_by_id"], name: "index_recommendation_deliveries_on_enqueued_by_id"
    t.index ["weekly_review_id", "sequence"], name: "idx_on_weekly_review_id_sequence_2ef8bfdad6", unique: true
    t.index ["weekly_review_id"], name: "index_recommendation_deliveries_on_weekly_review_id"
  end

  create_table "ruby_llm_batches", force: :cascade do |t|
    t.string "provider_batch_id", null: false
    t.string "provider", null: false
    t.string "status", null: false
    t.string "raw_status"
    t.boolean "completed", default: false, null: false
    t.string "chat_type"
    t.string "batch_protocol"
    t.jsonb "chat_ids", default: []
    t.jsonb "request_counts"
    t.jsonb "reported_cost"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "provider_batch_id"], name: "index_ruby_llm_batches_on_provider_and_provider_batch_id", unique: true
    t.index ["status"], name: "index_ruby_llm_batches_on_status"
  end

  create_table "ruby_llm_chat_files", force: :cascade do |t|
    t.string "chat_type", null: false
    t.bigint "chat_id", null: false
    t.string "owner_type"
    t.bigint "owner_id"
    t.string "path", null: false
    t.string "content_type"
    t.bigint "byte_size"
    t.string "digest"
    t.text "text"
    t.string "read_digest"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chat_type", "chat_id", "path"], name: "index_ruby_llm_chat_files_on_chat_type_and_chat_id_and_path"
    t.index ["owner_type", "owner_id"], name: "index_ruby_llm_chat_files_on_owner_type_and_owner_id"
  end

  create_table "ruby_llm_mcp_credentials", force: :cascade do |t|
    t.string "owner_type"
    t.bigint "owner_id"
    t.string "key", null: false
    t.text "data"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_ruby_llm_mcp_credentials_on_key", unique: true
    t.index ["owner_type", "owner_id"], name: "index_ruby_llm_mcp_credentials_on_owner"
  end

  create_table "ruby_llm_models", force: :cascade do |t|
    t.string "model_id", null: false
    t.string "name", null: false
    t.string "provider", null: false
    t.string "family"
    t.datetime "model_created_at"
    t.integer "context_window"
    t.integer "max_output_tokens"
    t.date "knowledge_cutoff"
    t.jsonb "modalities", default: {}
    t.jsonb "capabilities", default: []
    t.jsonb "pricing", default: {}
    t.jsonb "metadata", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "unlisted_at"
    t.index ["capabilities"], name: "index_ruby_llm_models_on_capabilities", using: :gin
    t.index ["family"], name: "index_ruby_llm_models_on_family"
    t.index ["modalities"], name: "index_ruby_llm_models_on_modalities", using: :gin
    t.index ["provider", "model_id"], name: "index_ruby_llm_models_on_provider_and_model_id", unique: true
    t.index ["provider"], name: "index_ruby_llm_models_on_provider"
  end

  create_table "ruby_llm_provider_files", force: :cascade do |t|
    t.string "blob_key", null: false
    t.string "provider", null: false
    t.string "account", null: false
    t.text "file_id", null: false
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blob_key", "provider", "account"], name: "index_ruby_llm_provider_files_uniqueness", unique: true
  end

  create_table "ruby_llm_queued_messages", force: :cascade do |t|
    t.string "chat_type", null: false
    t.bigint "chat_id", null: false
    t.string "sender_type"
    t.bigint "sender_id"
    t.text "content"
    t.boolean "steer", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chat_type", "chat_id"], name: "index_ruby_llm_queued_messages_on_chat_type_and_chat_id"
    t.index ["sender_type", "sender_id"], name: "index_ruby_llm_queued_messages_on_sender_type_and_sender_id"
  end

  create_table "ruby_llm_tool_calls", force: :cascade do |t|
    t.string "tool_call_id", null: false
    t.string "name", null: false
    t.text "thought_signature"
    t.jsonb "arguments", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "message_id", null: false
    t.string "message_type", null: false
    t.string "result_type"
    t.bigint "result_id"
    t.string "provider_call_id"
    t.string "namespace"
    t.string "approval"
    t.boolean "remote", default: false, null: false
    t.datetime "claimed_until"
    t.jsonb "mcp_state"
    t.jsonb "mcp_result"
    t.index ["message_type", "message_id"], name: "index_ruby_llm_tool_calls_on_message_type_and_message_id"
    t.index ["name"], name: "index_ruby_llm_tool_calls_on_name"
    t.index ["result_type", "result_id"], name: "index_ruby_llm_tool_calls_on_result"
    t.index ["tool_call_id"], name: "index_ruby_llm_tool_calls_on_tool_call_id", unique: true
  end

  create_table "ruby_llm_usages", force: :cascade do |t|
    t.string "chat_type"
    t.bigint "chat_id"
    t.string "message_type"
    t.bigint "message_id"
    t.string "owner_type"
    t.bigint "owner_id"
    t.string "operation", null: false
    t.string "provider", null: false
    t.string "model", null: false
    t.string "status", null: false
    t.integer "input_tokens"
    t.integer "output_tokens"
    t.integer "cache_read_tokens"
    t.integer "cache_write_tokens"
    t.integer "thinking_tokens"
    t.integer "characters"
    t.decimal "audio_seconds", precision: 16, scale: 6
    t.integer "search_units"
    t.jsonb "server_tool_use"
    t.decimal "input_cost", precision: 16, scale: 10
    t.decimal "output_cost", precision: 16, scale: 10
    t.decimal "cache_read_cost", precision: 16, scale: 10
    t.decimal "cache_write_cost", precision: 16, scale: 10
    t.decimal "thinking_cost", precision: 16, scale: 10
    t.decimal "characters_cost", precision: 16, scale: 10
    t.decimal "audio_seconds_cost", precision: 16, scale: 10
    t.decimal "search_units_cost", precision: 16, scale: 10
    t.decimal "total_cost", precision: 16, scale: 10
    t.string "workflow_id"
    t.string "workflow_name"
    t.string "workflow_step_id"
    t.string "workflow_step_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chat_type", "chat_id"], name: "index_ruby_llm_usages_on_chat_type_and_chat_id"
    t.index ["message_type", "message_id"], name: "index_ruby_llm_usages_on_message_type_and_message_id"
    t.index ["owner_type", "owner_id"], name: "index_ruby_llm_usages_on_owner_type_and_owner_id"
    t.index ["status"], name: "index_ruby_llm_usages_on_status"
    t.index ["workflow_id"], name: "index_ruby_llm_usages_on_workflow_id"
    t.check_constraint "operation::text = ANY (ARRAY['chat'::text, 'embedding'::text, 'moderation'::text, 'image'::text, 'speech'::text, 'transcription'::text, 'ocr'::text, 'rerank'::text, 'judgment'::text, 'video'::text, 'research'::text, 'code_execution'::text])"
    t.check_constraint "status::text = ANY (ARRAY['pending'::text, 'succeeded'::text, 'failed'::text, 'cancelled'::text])"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.binary "channel", null: false
    t.binary "payload", null: false
    t.datetime "created_at", null: false
    t.bigint "channel_hash", null: false
    t.index ["channel"], name: "index_solid_cable_messages_on_channel"
    t.index ["channel_hash"], name: "index_solid_cable_messages_on_channel_hash"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.binary "key", null: false
    t.binary "value", null: false
    t.datetime "created_at", null: false
    t.bigint "key_hash", null: false
    t.integer "byte_size", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "test_outcomes", force: :cascade do |t|
    t.bigint "weekly_review_id", null: false
    t.string "result", null: false
    t.text "notes", null: false
    t.datetime "recorded_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["weekly_review_id"], name: "index_test_outcomes_on_weekly_review_id", unique: true
  end

  create_table "user_consents", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.integer "consent_type", null: false
    t.integer "status", default: 0, null: false
    t.string "ip_address"
    t.string "url"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "consent_type", "created_at"], name: "idx_user_consents_lookup"
    t.index ["user_id"], name: "index_user_consents_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.integer "role", default: 1, null: false
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.datetime "confirmed_at"
    t.string "global_uuid"
    t.jsonb "metadata", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "api_key_prefix"
    t.string "api_key_digest"
    t.datetime "api_key_created_at"
    t.boolean "staff", default: false, null: false
    t.index ["account_id"], name: "index_users_on_account_id"
    t.index ["api_key_prefix"], name: "index_users_on_api_key_prefix", unique: true, where: "(api_key_prefix IS NOT NULL)"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.index ["global_uuid"], name: "index_users_on_global_uuid", unique: true
    t.index ["staff"], name: "index_users_on_staff", where: "staff"
  end

  create_table "weekly_review_evidences", force: :cascade do |t|
    t.bigint "weekly_review_id", null: false
    t.bigint "evidence_item_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["evidence_item_id"], name: "index_weekly_review_evidences_on_evidence_item_id"
    t.index ["weekly_review_id", "evidence_item_id"], name: "index_weekly_review_evidence_uniqueness", unique: true
    t.index ["weekly_review_id"], name: "index_weekly_review_evidences_on_weekly_review_id"
  end

  create_table "weekly_reviews", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.date "week_of", null: false
    t.integer "status", default: 0, null: false
    t.integer "outcome_kind"
    t.bigint "selected_candidate_id"
    t.text "selection_reason"
    t.string "reply_code"
    t.datetime "prepared_at"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "week_of"], name: "index_weekly_reviews_on_account_id_and_week_of", unique: true
    t.index ["account_id"], name: "index_weekly_reviews_on_account_id"
    t.index ["reply_code"], name: "index_weekly_reviews_on_reply_code", unique: true, where: "(reply_code IS NOT NULL)"
    t.index ["selected_candidate_id"], name: "index_weekly_reviews_on_selected_candidate_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "ai_calls", "accounts"
  add_foreign_key "ai_calls", "users"
  add_foreign_key "analysis_runs", "users", column: "initiated_by_id"
  add_foreign_key "analysis_runs", "weekly_reviews"
  add_foreign_key "candidate_evidences", "evidence_items"
  add_foreign_key "candidate_evidences", "experiment_candidates"
  add_foreign_key "candidate_revisions", "weekly_reviews"
  add_foreign_key "chats", "ruby_llm_models"
  add_foreign_key "chats", "users"
  add_foreign_key "competitor_programs", "accounts"
  add_foreign_key "connected_services", "users"
  add_foreign_key "evidence_items", "accounts"
  add_foreign_key "evidence_items", "competitor_programs"
  add_foreign_key "experiment_briefs", "weekly_reviews"
  add_foreign_key "experiment_candidates", "analysis_runs"
  add_foreign_key "experiment_candidates", "weekly_reviews"
  add_foreign_key "invite_codes", "users", column: "created_by_user_id"
  add_foreign_key "invite_codes", "users", column: "used_by_user_id"
  add_foreign_key "journey_events", "journey_profiles"
  add_foreign_key "journey_frames", "journey_events"
  add_foreign_key "journey_profiles", "journey_reports"
  add_foreign_key "journey_reports", "accounts"
  add_foreign_key "messages", "chats"
  add_foreign_key "payments", "accounts"
  add_foreign_key "payments", "users", column: "payer_id"
  add_foreign_key "pilot_profiles", "accounts"
  add_foreign_key "prompt_engine_eval_results", "prompt_engine_eval_runs", column: "eval_run_id"
  add_foreign_key "prompt_engine_eval_results", "prompt_engine_test_cases", column: "test_case_id"
  add_foreign_key "prompt_engine_eval_runs", "prompt_engine_eval_sets", column: "eval_set_id"
  add_foreign_key "prompt_engine_eval_runs", "prompt_engine_prompt_versions", column: "prompt_version_id"
  add_foreign_key "prompt_engine_eval_sets", "prompt_engine_prompts", column: "prompt_id"
  add_foreign_key "prompt_engine_parameters", "prompt_engine_prompts", column: "prompt_id"
  add_foreign_key "prompt_engine_playground_run_results", "prompt_engine_prompt_versions", column: "prompt_version_id"
  add_foreign_key "prompt_engine_prompt_versions", "prompt_engine_prompts", column: "prompt_id"
  add_foreign_key "prompt_engine_test_cases", "prompt_engine_eval_sets", column: "eval_set_id"
  add_foreign_key "prompt_engine_workflow_runs", "prompt_engine_workflows", column: "workflow_id"
  add_foreign_key "railspress_content_element_versions", "railspress_content_elements", column: "content_element_id"
  add_foreign_key "railspress_content_elements", "railspress_content_groups", column: "content_group_id"
  add_foreign_key "railspress_posts", "railspress_categories", column: "category_id"
  add_foreign_key "railspress_taggings", "railspress_tags", column: "tag_id"
  add_foreign_key "recommendation_decisions", "weekly_reviews"
  add_foreign_key "recommendation_deliveries", "users", column: "enqueued_by_id"
  add_foreign_key "recommendation_deliveries", "weekly_reviews"
  add_foreign_key "sessions", "users"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "test_outcomes", "weekly_reviews"
  add_foreign_key "user_consents", "users"
  add_foreign_key "users", "accounts"
  add_foreign_key "weekly_review_evidences", "evidence_items"
  add_foreign_key "weekly_review_evidences", "weekly_reviews"
  add_foreign_key "weekly_reviews", "accounts"
  add_foreign_key "weekly_reviews", "experiment_candidates", column: "selected_candidate_id"
end
