class CreateUserConsents < ActiveRecord::Migration[8.0]
  def change
    create_table :user_consents do |t|
      t.references :user, null: false, foreign_key: true
      t.integer :consent_type, null: false
      t.integer :status, null: false, default: 0
      t.string :ip_address
      t.string :url
      t.string :user_agent

      t.timestamps
    end

    add_index :user_consents, [:user_id, :consent_type, :created_at],
              name: "idx_user_consents_lookup"
  end
end
