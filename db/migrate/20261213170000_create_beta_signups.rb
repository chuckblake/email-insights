# frozen_string_literal: true

class CreateBetaSignups < ActiveRecord::Migration[8.2]
  def change
    create_table :beta_signups do |t|
      t.string :email, null: false
      t.string :token, null: false
      t.timestamps
      t.index :email, unique: true
      t.index :token, unique: true
    end
  end
end
