class CreateMondayExperimentDomain < ActiveRecord::Migration[8.2]
  def change
    create_table :pilot_profiles do |t|
      t.references :account, null: false, foreign_key: true, index: { unique: true }
      t.string :lifecycle_lead_email, null: false
      t.jsonb :data, null: false, default: {}
      t.integer :status, null: false, default: 0
      t.boolean :paid_or_budgeted, null: false, default: false
      t.boolean :asked_to_continue, null: false, default: false
      t.timestamps
    end

    create_table :competitor_programs do |t|
      t.references :account, null: false, foreign_key: true
      t.string :name, null: false
      t.boolean :active, null: false, default: true
      t.text :source_notes
      t.timestamps
    end
    add_index :competitor_programs, [:account_id, :name], unique: true

    create_table :evidence_items do |t|
      t.references :account, null: false, foreign_key: true
      t.references :competitor_program, null: false, foreign_key: true
      t.string :source_url, null: false
      t.string :comparison_url
      t.datetime :captured_at, null: false
      t.text :observation, null: false
      t.integer :collection_method, null: false
      t.date :retained_until
      t.timestamps
    end
    add_index :evidence_items, [:account_id, :captured_at]

    create_table :weekly_reviews do |t|
      t.references :account, null: false, foreign_key: true
      t.date :week_of, null: false
      t.integer :status, null: false, default: 0
      t.integer :outcome_kind
      t.bigint :selected_candidate_id
      t.text :selection_reason
      t.string :reply_code
      t.datetime :prepared_at
      t.integer :lock_version, null: false, default: 0
      t.timestamps
    end
    add_index :weekly_reviews, [:account_id, :week_of], unique: true
    add_index :weekly_reviews, :reply_code, unique: true, where: "reply_code IS NOT NULL"

    create_table :weekly_review_evidences do |t|
      t.references :weekly_review, null: false, foreign_key: true
      t.references :evidence_item, null: false, foreign_key: true
      t.timestamps
    end
    add_index :weekly_review_evidences, [:weekly_review_id, :evidence_item_id],
      unique: true, name: "index_weekly_review_evidence_uniqueness"

    create_table :analysis_runs do |t|
      t.references :weekly_review, null: false, foreign_key: true
      t.references :initiated_by, null: false, foreign_key: { to_table: :users }
      t.integer :status, null: false, default: 0
      t.string :model, null: false
      t.jsonb :response_payload, null: false, default: {}
      t.text :error_message
      t.datetime :started_at
      t.datetime :completed_at
      t.timestamps
    end

    create_table :experiment_candidates do |t|
      t.references :weekly_review, null: false, foreign_key: true
      t.references :analysis_run, null: false, foreign_key: true
      t.string :title, null: false
      t.string :lifecycle_stage, null: false
      t.text :observed, null: false
      t.text :inference, null: false
      t.text :alternative_explanation, null: false
      t.integer :confidence, null: false
      t.text :customer_relevance, null: false
      t.text :hypothesis, null: false
      t.string :audience, null: false
      t.text :trigger, null: false
      t.text :bounded_change, null: false
      t.jsonb :data, null: false, default: {}
      t.string :primary_metric, null: false
      t.string :duration_or_sample_rule, null: false
      t.text :kill_condition, null: false
      t.text :expected_effect, null: false
      t.integer :evidence_score, null: false
      t.integer :novelty_score, null: false
      t.integer :relevance_score, null: false
      t.boolean :durable_learning, null: false, default: false
      t.integer :position, null: false
      t.timestamps
    end
    add_index :experiment_candidates, [:weekly_review_id, :position], unique: true
    add_foreign_key :weekly_reviews, :experiment_candidates, column: :selected_candidate_id
    add_index :weekly_reviews, :selected_candidate_id

    create_table :candidate_evidences do |t|
      t.references :experiment_candidate, null: false, foreign_key: true
      t.references :evidence_item, null: false, foreign_key: true
      t.timestamps
    end
    add_index :candidate_evidences, [:experiment_candidate_id, :evidence_item_id],
      unique: true, name: "index_candidate_evidence_uniqueness"

    create_table :recommendation_deliveries do |t|
      t.references :weekly_review, null: false, foreign_key: true
      t.integer :sequence, null: false
      t.string :recipient, null: false
      t.datetime :enqueued_at, null: false
      t.references :enqueued_by, null: false, foreign_key: { to_table: :users }
      t.timestamps
    end
    add_index :recommendation_deliveries, [:weekly_review_id, :sequence], unique: true

    create_table :recommendation_decisions do |t|
      t.references :weekly_review, null: false, foreign_key: true
      t.integer :sequence, null: false
      t.integer :action, null: false
      t.text :feedback
      t.integer :pass_reason
      t.integer :review_seconds, null: false
      t.boolean :judged_new_or_reframed, null: false, default: false
      t.datetime :decided_at, null: false
      t.timestamps
    end
    add_index :recommendation_decisions, [:weekly_review_id, :sequence], unique: true

    create_table :candidate_revisions do |t|
      t.references :weekly_review, null: false, foreign_key: true, index: { unique: true }
      t.jsonb :revision_data, null: false, default: {}
      t.datetime :revised_at, null: false
      t.timestamps
    end

    create_table :experiment_briefs do |t|
      t.references :weekly_review, null: false, foreign_key: true, index: { unique: true }
      t.text :content, null: false
      t.timestamps
    end

    create_table :test_outcomes do |t|
      t.references :weekly_review, null: false, foreign_key: true, index: { unique: true }
      t.string :result, null: false
      t.text :notes, null: false
      t.datetime :recorded_at, null: false
      t.timestamps
    end
  end
end
