# frozen_string_literal: true

class InstallSharedSolidCache < ActiveRecord::Migration[8.2]
  def up
    return if table_exists?(:solid_cache_entries)

    create_table :solid_cache_entries do |t|
      t.binary :key, null: false
      t.binary :value, null: false
      t.datetime :created_at, null: false
      t.bigint :key_hash, null: false
      t.integer :byte_size, null: false
      t.index :byte_size
      t.index [:key_hash, :byte_size]
      t.index :key_hash, unique: true
    end
  end

  # The table might have existed before this migration.
  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
