require "rails_helper"

RSpec.describe PaymentMailer, type: :mailer do
  fixtures :accounts, :users, :payments

  describe "#confirmation" do
    let(:payment) { payments(:completed_payment) }
    let(:mail) { described_class.confirmation(payment) }

    it "sends to the payer's email" do
      expect(mail.to).to eq([payment.payer.email_address])
    end

    it "has the correct subject" do
      expect(mail.subject).to include("Payment Confirmed")
    end
  end

  describe "#refund_confirmation" do
    let(:payment) { payments(:refunded_payment) }
    let(:mail) { described_class.refund_confirmation(payment) }

    it "sends to the payer's email" do
      expect(mail.to).to eq([payment.payer.email_address])
    end

    it "has the correct subject" do
      expect(mail.subject).to include("Refund Processed")
    end
  end
end
