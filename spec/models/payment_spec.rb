require "rails_helper"

# == Schema Information
#
# Table name: payments
# Database name: primary
#
#  id                         :bigint           not null, primary key
#  access_ends_at             :datetime
#  access_months              :integer          not null
#  access_starts_at           :datetime
#  amount_cents               :integer          not null
#  currency                   :string           default("usd")
#  refunded_at                :datetime
#  status                     :string           default("pending"), not null
#  created_at                 :datetime         not null
#  updated_at                 :datetime         not null
#  account_id                 :bigint           not null
#  payer_id                   :bigint           not null
#  stripe_checkout_session_id :string
#  stripe_payment_intent_id   :string
#
# Indexes
#
#  index_payments_on_account_id                  (account_id)
#  index_payments_on_account_id_and_status       (account_id,status)
#  index_payments_on_payer_id                    (payer_id)
#  index_payments_on_stripe_checkout_session_id  (stripe_checkout_session_id) UNIQUE
#  index_payments_on_stripe_payment_intent_id    (stripe_payment_intent_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#  fk_rails_...  (payer_id => users.id)
#
RSpec.describe Payment, type: :model do
  fixtures :accounts, :users, :payments

  describe "status" do
    it "defaults to pending" do
      payment = Payment.new
      expect(payment.status).to eq("pending")
    end
  end

  describe ".successful" do
    it "returns only completed payments" do
      expect(Payment.successful).to include(payments(:completed_payment))
      expect(Payment.successful).not_to include(payments(:pending_payment))
      expect(Payment.successful).not_to include(payments(:refunded_payment))
    end
  end

  describe "#refundable?" do
    it "returns true for completed payment within refund window" do
      payment = payments(:completed_payment)
      expect(payment).to be_refundable
    end

    it "returns false for pending payment" do
      payment = payments(:pending_payment)
      expect(payment).not_to be_refundable
    end

    it "returns false for already refunded payment" do
      payment = payments(:refunded_payment)
      expect(payment).not_to be_refundable
    end
  end

  describe "#activate!" do
    it "sets access period on a completed payment" do
      payment = payments(:completed_payment)
      payment.update!(access_starts_at: nil, access_ends_at: nil)
      freeze_time do
        payment.activate!
        expect(payment.access_starts_at).to eq(Time.current)
        expect(payment.access_ends_at).to be_present
      end
    end

    it "does nothing for a pending payment" do
      payment = payments(:pending_payment)
      payment.activate!
      expect(payment.access_starts_at).to be_nil
    end
  end

  describe "#process_refund!" do
    it "marks payment as refunded" do
      payment = payments(:completed_payment)
      payment.process_refund!
      expect(payment.status).to eq("refunded")
      expect(payment.refunded_at).to be_present
    end
  end
end
