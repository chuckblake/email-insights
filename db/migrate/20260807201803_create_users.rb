class CreateUsers < ActiveRecord::Migration[8.0]
  def change
    # jsonb on PostgreSQL; SQLite has no jsonb, so fall back to json (text-backed).
    metadata_type = connection.adapter_name.downcase.include?("sqlite") ? :json : :jsonb

    create_table :users do |t|
      t.references :account, null: false, foreign_key: true
      t.string :email_address, null: false
      t.string :password_digest, null: false
      t.integer :role, default: 1, null: false
      t.string :first_name, null: false
      t.string :last_name, null: false
      t.datetime :confirmed_at
      t.string :global_uuid
      t.column :metadata, metadata_type, default: {}

      t.timestamps
    end

    add_index :users, :email_address, unique: true
    add_index :users, :global_uuid, unique: true
  end
end
