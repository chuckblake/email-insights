class CreatePayments < ActiveRecord::Migration[8.0]
  def change
    create_table :payments do |t|
      t.references :account, null: false, foreign_key: true
      t.references :payer, null: false, foreign_key: { to_table: :users }

      # Stripe identifiers
      t.string :stripe_checkout_session_id, index: { unique: true }
      t.string :stripe_payment_intent_id, index: true

      # Payment details
      t.integer :amount_cents, null: false
      t.string :currency, default: "usd"
      t.string :status, null: false, default: "pending"

      # Access period
      t.integer :access_months, null: false
      t.datetime :access_starts_at
      t.datetime :access_ends_at

      # Refund tracking
      t.datetime :refunded_at

      t.timestamps
    end

    add_index :payments, [:account_id, :status]
  end
end
