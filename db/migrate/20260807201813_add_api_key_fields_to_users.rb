class AddApiKeyFieldsToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :api_key_prefix, :string
    add_column :users, :api_key_digest, :string
    add_column :users, :api_key_created_at, :datetime
    add_index :users, :api_key_prefix, unique: true, where: "api_key_prefix IS NOT NULL"
  end
end
