require "rails_helper"

RSpec.describe VerifyPendingPaymentsJob, type: :job do
  fixtures :accounts, :users, :payments

  let(:payment) { payments(:pending_payment) }

  def mock_stripe_session(payment_status:, payment_intent: "pi_recovered", status: "complete")
    OpenStruct.new(
      payment_status: payment_status,
      payment_intent: payment_intent,
      status: status
    )
  end

  describe "#perform" do
    context "when Stripe reports payment as paid" do
      before do
        payment.update!(created_at: 2.hours.ago)
        allow(Stripe::Checkout::Session).to receive(:retrieve)
          .with(payment.stripe_checkout_session_id)
          .and_return(mock_stripe_session(payment_status: "paid"))
      end

      it "marks the payment as completed" do
        described_class.perform_now

        expect(payment.reload.status).to eq("completed")
      end

      it "stores the payment intent id" do
        described_class.perform_now

        expect(payment.reload.stripe_payment_intent_id).to eq("pi_recovered")
      end

      it "sends a confirmation email" do
        expect { described_class.perform_now }
          .to have_enqueued_mail(PaymentMailer, :confirmation)
      end
    end

    context "when payment was created recently" do
      it "skips payments less than 1 hour old" do
        payment.update!(created_at: 30.minutes.ago)

        expect(Stripe::Checkout::Session).not_to receive(:retrieve)

        described_class.perform_now
      end
    end

    context "when Stripe session is expired and unpaid" do
      before do
        payment.update!(created_at: 2.hours.ago)
        allow(Stripe::Checkout::Session).to receive(:retrieve)
          .with(payment.stripe_checkout_session_id)
          .and_return(mock_stripe_session(payment_status: "unpaid", status: "expired"))
      end

      it "destroys the expired payment" do
        expect { described_class.perform_now }
          .to change(Payment, :count).by(-1)
      end
    end

    context "when Stripe session is unpaid but not expired" do
      before do
        payment.update!(created_at: 2.hours.ago)
        allow(Stripe::Checkout::Session).to receive(:retrieve)
          .with(payment.stripe_checkout_session_id)
          .and_return(mock_stripe_session(payment_status: "unpaid", status: "open"))
      end

      it "does not destroy the payment" do
        expect { described_class.perform_now }
          .not_to change(Payment, :count)
      end
    end

    context "idempotency" do
      before do
        payment.update!(created_at: 2.hours.ago)
        allow(Stripe::Checkout::Session).to receive(:retrieve)
          .and_return(mock_stripe_session(payment_status: "paid"))
      end

      it "is safe to run twice: the second run does not re-activate or re-send email" do
        described_class.perform_now
        access_ends_at = payment.reload.access_ends_at

        expect { described_class.perform_now }
          .not_to have_enqueued_mail(PaymentMailer, :confirmation)
        expect(payment.reload.access_ends_at).to eq(access_ends_at)
      end

      it "skips activation when the payment was completed mid-flight (row-lock guard)" do
        # Simulates the webhook winning the race after the pending-scope query:
        # activate_payment must re-check status under the lock and no-op.
        payment.update!(status: :completed)
        session = mock_stripe_session(payment_status: "paid")

        expect {
          described_class.new.send(:verify_payment, payment)
        }.not_to have_enqueued_mail(PaymentMailer, :confirmation)
        expect(payment.reload.stripe_payment_intent_id).not_to eq(session.payment_intent)
      end
    end

    context "when Stripe raises an error" do
      it "does not raise on Stripe errors" do
        payment.update!(created_at: 2.hours.ago)
        allow(Stripe::Checkout::Session).to receive(:retrieve)
          .and_raise(Stripe::InvalidRequestError.new("No such session", "id"))

        expect { described_class.perform_now }.not_to raise_error
      end
    end
  end
end
