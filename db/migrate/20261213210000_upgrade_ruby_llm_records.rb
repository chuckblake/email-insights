# frozen_string_literal: true

class UpgradeRubyLlmRecords < ActiveRecord::Migration[8.2]
  def up
    # PostgreSQL applies the entire migration in one transaction.
    return if table_exists?(:ruby_llm_models) && !table_exists?(:models)

    rename_table :models, :ruby_llm_models
    add_column :ruby_llm_models, :unlisted_at, :datetime
    migrate_chats
    migrate_tool_calls
    create_supporting_tables
    migrate_messages
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Restore the pre-upgrade backup to recover RubyLLM 1 records"
  end

  private

  def migrate_chats
    rename_column :chats, :model_id, :ruby_llm_model_id
    add_column :chats, :cancelled, :boolean, null: false, default: false
    add_column :chats, :claim_token, :string
    add_column :chats, :claimed_until, :datetime
    add_index :chats, :claimed_until, where: "claim_token IS NOT NULL"

    # An old chat could have no model. Prefer its most recent recorded model,
    # then use the former default for any remaining (including empty) chats.
    execute <<~SQL
      UPDATE chats SET ruby_llm_model_id = (
        SELECT model_id FROM messages
        WHERE chat_id = chats.id AND model_id IS NOT NULL
        ORDER BY created_at DESC, id DESC LIMIT 1
      ) WHERE ruby_llm_model_id IS NULL
    SQL
    execute <<~SQL
      INSERT INTO ruby_llm_models (provider, model_id, name, created_at, updated_at)
      SELECT 'openai', 'gpt-5.4', 'GPT-5.4', NOW(), NOW()
      WHERE EXISTS (SELECT 1 FROM chats WHERE ruby_llm_model_id IS NULL)
      ON CONFLICT (provider, model_id) DO NOTHING
    SQL
    execute <<~SQL
      UPDATE chats SET ruby_llm_model_id = (
        SELECT id FROM ruby_llm_models WHERE provider = 'openai' AND model_id = 'gpt-5.4'
      ) WHERE ruby_llm_model_id IS NULL
    SQL
    change_column_null :chats, :ruby_llm_model_id, false
  end

  def migrate_tool_calls
    rename_table :tool_calls, :ruby_llm_tool_calls
    remove_foreign_key :ruby_llm_tool_calls, :messages
    remove_index :ruby_llm_tool_calls, :message_id
    add_column :ruby_llm_tool_calls, :message_type, :string, null: false, default: "Message"
    change_column_default :ruby_llm_tool_calls, :message_type, nil
    add_index :ruby_llm_tool_calls, [ :message_type, :message_id ]
    add_reference :ruby_llm_tool_calls, :result, polymorphic: true
    change_table :ruby_llm_tool_calls do |t|
      t.string :provider_call_id, :namespace, :approval
      t.boolean :remote, default: false, null: false
      t.datetime :claimed_until
      t.jsonb :mcp_state, :mcp_result
    end

    # A scalar subquery fails safely if corrupt data has multiple results
    # for a single call, instead of silently discarding a link.
    execute <<~SQL
      UPDATE ruby_llm_tool_calls AS calls SET (result_type, result_id) = (
        SELECT 'Message', id FROM messages WHERE tool_call_id = calls.id
      )
    SQL
    remove_reference :messages, :tool_call, foreign_key: { to_table: :ruby_llm_tool_calls }
  end

  def migrate_messages
    rename_column :messages, :content_raw, :raw_content
    change_column :messages, :raw_content, :jsonb, using: "raw_content::jsonb"
    change_table :messages do |t|
      t.boolean :cache_until_here, default: false, null: false
      t.string :cache_ttl, :phase, :finish_reason
      t.jsonb :citations, :server_tool_calls, :raw_reasoning
      t.text :continuation
    end
    execute <<~SQL
      INSERT INTO ruby_llm_usages (
        chat_type, chat_id, message_type, message_id, operation, provider, model, status,
        input_tokens, output_tokens, cache_read_tokens, cache_write_tokens, thinking_tokens, created_at, updated_at
      )
      SELECT 'Chat', m.chat_id, 'Message', m.id, 'chat', model.provider, model.model_id, 'succeeded',
             m.input_tokens, m.output_tokens, m.cached_tokens, m.cache_creation_tokens, m.thinking_tokens,
             m.created_at, m.updated_at
      FROM messages m JOIN chats c ON c.id = m.chat_id
      JOIN ruby_llm_models model ON model.id = COALESCE(m.model_id, c.ruby_llm_model_id)
      WHERE m.model_id IS NOT NULL OR COALESCE(m.input_tokens, m.output_tokens, m.cached_tokens,
                                               m.cache_creation_tokens, m.thinking_tokens) IS NOT NULL
    SQL
    remove_reference :messages, :model, foreign_key: { to_table: :ruby_llm_models }
    remove_columns :messages, :input_tokens, :output_tokens, :cached_tokens, :cache_creation_tokens, :thinking_tokens
  end

  # Supporting records from the RubyLLM 2.2 install generator.
  def create_supporting_tables
    create_table :ruby_llm_mcp_credentials, id: :bigint do |t|
      t.references :owner, polymorphic: true, type: :bigint
      t.string :key, null: false
      t.text :data
      t.timestamps

      t.index :key, unique: true
    end

    create_table :ruby_llm_usages, id: :bigint do |t|
      t.references :chat, polymorphic: true, type: :bigint, index: false
      t.references :message, polymorphic: true, type: :bigint, index: false
      t.references :owner, polymorphic: true, type: :bigint, index: false
      t.string :operation, null: false
      t.string :provider, null: false
      t.string :model, null: false
      t.string :status, null: false
      t.integer :input_tokens
      t.integer :output_tokens
      t.integer :cache_read_tokens
      t.integer :cache_write_tokens
      t.integer :thinking_tokens
      t.integer :characters
      t.decimal :audio_seconds, precision: 16, scale: 6
      t.integer :search_units

      t.jsonb :server_tool_use

      t.decimal :input_cost, precision: 16, scale: 10
      t.decimal :output_cost, precision: 16, scale: 10
      t.decimal :cache_read_cost, precision: 16, scale: 10
      t.decimal :cache_write_cost, precision: 16, scale: 10
      t.decimal :thinking_cost, precision: 16, scale: 10
      t.decimal :characters_cost, precision: 16, scale: 10
      t.decimal :audio_seconds_cost, precision: 16, scale: 10
      t.decimal :search_units_cost, precision: 16, scale: 10
      t.decimal :total_cost, precision: 16, scale: 10
      t.string :workflow_id
      t.string :workflow_name
      t.string :workflow_step_id
      t.string :workflow_step_name
      t.timestamps

      t.index [ :chat_type, :chat_id ]
      t.index [ :message_type, :message_id ]
      t.index [ :owner_type, :owner_id ]
      t.index :status
      t.index :workflow_id
      t.check_constraint "operation::text IN ('chat', 'embedding', 'moderation', 'image', 'speech', 'transcription', 'ocr', 'rerank', 'judgment', 'video', 'research', 'code_execution')"
      t.check_constraint "status::text IN ('pending', 'succeeded', 'failed', 'cancelled')"
    end

    create_table :ruby_llm_queued_messages, id: :bigint do |t|
      t.references :chat, polymorphic: true, null: false, type: :bigint, index: false
      t.references :sender, polymorphic: true, type: :bigint, index: false
      t.text :content
      t.boolean :steer, default: true, null: false
      t.timestamps

      t.index [ :chat_type, :chat_id ]
      t.index [ :sender_type, :sender_id ]
    end

    create_table :ruby_llm_chat_files, id: :bigint do |t|
      t.references :chat, polymorphic: true, null: false, type: :bigint, index: false
      t.references :owner, polymorphic: true, type: :bigint, index: false
      t.string :path, null: false
      t.string :content_type
      t.bigint :byte_size
      t.string :digest
      t.text :text
      t.string :read_digest
      t.timestamps

      t.index [ :chat_type, :chat_id, :path ]
      t.index [ :owner_type, :owner_id ]
    end

    create_table :ruby_llm_batches, id: :bigint do |t|
      t.string :provider_batch_id, null: false
      t.string :provider, null: false
      t.string :status, null: false
      t.string :raw_status
      t.boolean :completed, null: false, default: false
      t.string :chat_type
      t.string :batch_protocol

      t.jsonb :chat_ids, default: []
      t.jsonb :request_counts
      t.jsonb :reported_cost

      t.timestamps

      t.index [ :provider, :provider_batch_id ], unique: true
      t.index :status
    end

    create_table :ruby_llm_provider_files, id: :bigint do |t|
      t.string :blob_key, null: false
      t.string :provider, null: false
      t.string :account, null: false
      t.text :file_id, null: false
      t.datetime :expires_at
      t.timestamps

      t.index [ :blob_key, :provider, :account ], unique: true, name: "index_ruby_llm_provider_files_uniqueness"
    end
  end
end
