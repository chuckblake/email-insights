class CreateInviteCodes < ActiveRecord::Migration[8.0]
  def change
    create_table :invite_codes do |t|
      t.string :code, null: false
      t.string :label
      t.datetime :expires_at
      t.datetime :used_at
      t.references :used_by_user, foreign_key: { to_table: :users }
      t.references :created_by_user, null: false, foreign_key: { to_table: :users }
      t.integer :status, null: false, default: 0

      t.timestamps
    end

    add_index :invite_codes, :code, unique: true
    add_index :invite_codes, :used_at
    add_index :invite_codes, :expires_at
  end
end
