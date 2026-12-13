# frozen_string_literal: true

require "rails_helper"
require_relative "../../db/migrate/20261213210000_upgrade_ruby_llm_records"

RSpec.describe UpgradeRubyLlmRecords do
  let(:db) { ActiveRecord::Base.connection }

  # Use the original migrations in a transaction-local PostgreSQL schema.
  # The normal test schema is never a target of the upgrade.
  around do |example|
    original_path = db.schema_search_path
    schema = "chat_upgrade_#{SecureRandom.hex(6)}"
    db.transaction(requires_new: true) do
      db.execute("CREATE SCHEMA #{schema}")
      db.schema_search_path = schema
      example.run
      raise ActiveRecord::Rollback
    end
  ensure
    db.schema_search_path = original_path
  end

  before do
    Dir[Rails.root.join("db/migrate/2026080800187[0-4]_*.rb")].sort.each do |file|
      require file
      klass = File.basename(file, ".rb").sub(/\A\d+_/, "").camelize.constantize
      klass.new.suppress_messages { klass.new.migrate(:up) }
    end
    db.execute <<~SQL
      INSERT INTO models (id, provider, model_id, name, created_at, updated_at)
        VALUES (10, 'anthropic', 'claude-haiku-4-5', 'Haiku', NOW(), NOW());
      INSERT INTO chats (id, model_id, created_at, updated_at)
        VALUES (20, 10, NOW(), NOW()), (21, NULL, NOW(), NOW());
      INSERT INTO messages (id, chat_id, model_id, role, content, content_raw, input_tokens, output_tokens,
                            cached_tokens, cache_creation_tokens, thinking_tokens, created_at, updated_at)
        VALUES (30, 20, 10, 'assistant', 'Lookup', '{"key":1}', 100, 20, 4, 5, 6, NOW(), NOW());
      INSERT INTO tool_calls (id, message_id, tool_call_id, name, arguments, created_at, updated_at)
        VALUES (40, 30, 'call_one', 'lookup', '{"q":"test"}', NOW(), NOW());
      INSERT INTO messages (id, chat_id, tool_call_id, role, content, created_at, updated_at)
        VALUES (31, 20, 40, 'tool', 'Found', NOW(), NOW());
    SQL
  end

  it "preserves conversations, tool links, content and usage on upgrade and repeat" do
    migration = described_class.new
    2.times do
      migration.suppress_messages { migration.migrate(:up) }

      expect(db.select_rows("SELECT id FROM chats ORDER BY id")).to eq([ [ 20 ], [ 21 ] ])
      expect(db.select_rows("SELECT id, chat_id, content FROM messages ORDER BY id"))
        .to eq([ [ 30, 20, "Lookup" ], [ 31, 20, "Found" ] ])
      expect(db.select_value("SELECT raw_content->>'key' FROM messages WHERE id = 30")).to eq("1")
      expect(db.select_rows("SELECT id, model_id FROM ruby_llm_models ORDER BY id DESC")).to include([ 10, "claude-haiku-4-5" ])
      expect(db.select_value("SELECT ruby_llm_model_id FROM chats WHERE id = 20")).to eq(10)
      expect(db.select_value("SELECT ruby_llm_model_id FROM chats WHERE id = 21")).to be_present
      expect(db.select_rows("SELECT id, message_type, message_id, result_type, result_id, arguments->>'q' FROM ruby_llm_tool_calls"))
        .to eq([ [ 40, "Message", 30, "Message", 31, "test" ] ])
      expect(db.select_rows(<<~SQL)).to eq([ [ 30, "claude-haiku-4-5", 100, 20, 4, 5, 6 ] ])
        SELECT message_id, model, input_tokens, output_tokens, cache_read_tokens, cache_write_tokens, thinking_tokens
        FROM ruby_llm_usages
      SQL
    end
  end
end
