class CreateAiCalls < ActiveRecord::Migration[8.0]
  def change
    # jsonb on PostgreSQL; SQLite has no jsonb, so fall back to json (text-backed).
    metadata_type = connection.adapter_name.downcase.include?("sqlite") ? :json : :jsonb

    create_table :ai_calls do |t|
      # Both nullable: some calls are accountless (system jobs, anonymous demo
      # usage). When a user is known, the account is resolved from it.
      t.references :account, null: true, foreign_key: true, index: false
      t.references :user, null: true, foreign_key: true

      t.string :provider, null: false
      t.string :model, null: false
      # Machine-readable call site, e.g. "summarize" or "app_demo.greeting".
      t.string :purpose, null: false

      # Extracted from the provider response when available — null (never
      # estimated) when a provider response lacks usage data.
      t.integer :input_tokens
      t.integer :output_tokens
      t.integer :latency_ms
      # Integer micro-USD (1_000_000 = $1) avoids float money. Null when the
      # model has no configured price or token counts are unknown.
      t.bigint :cost_micro_usd

      t.integer :status, null: false, default: 0
      t.string :error_class
      t.column :metadata, metadata_type, null: false, default: {}

      t.timestamps
    end

    add_index :ai_calls, [:account_id, :created_at]
    add_index :ai_calls, :purpose
  end
end
