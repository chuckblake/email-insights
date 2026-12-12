require "rails_helper"

RSpec.describe "Webhooks::Stripe", type: :request do
  fixtures :accounts, :users, :payments

  let(:webhook_secret) { "whsec_test_secret" }
  let(:stripe_signature) { "t=1234567890,v1=test_signature" }

  before do
    allow(Rails.application.credentials).to receive(:dig)
      .with(:stripe, :webhook_secret)
      .and_return(webhook_secret)
  end

  def post_webhook(event)
    allow(Stripe::Webhook).to receive(:construct_event).and_return(event)
    post webhooks_stripe_path,
      params: event.to_json,
      headers: { "HTTP_STRIPE_SIGNATURE" => stripe_signature }
  end

  def stripe_event(type:, data:)
    OpenStruct.new(
      type: type,
      data: OpenStruct.new(object: OpenStruct.new(data))
    )
  end

  describe "POST /webhooks/stripe with real signature verification" do
    let(:webhook_secret) { SecureRandom.hex(32) }
    let(:payment) { payments(:pending_payment) }
    let(:body) do
      {
        id: "evt_local", object: "event", type: "checkout.session.completed",
        data: { object: { object: "checkout.session", id: payment.stripe_checkout_session_id, payment_intent: "pi_local" } }
      }.to_json
    end

    def signature_for(payload, secret: webhook_secret)
      timestamp = Time.now
      signature = Stripe::Webhook::Signature.compute_signature(timestamp, payload, secret)
      Stripe::Webhook::Signature.generate_header(timestamp, signature)
    end

    def deliver(payload, signature: nil)
      headers = { "CONTENT_TYPE" => "application/json" }
      headers["HTTP_STRIPE_SIGNATURE"] = signature if signature
      post webhooks_stripe_path, params: payload, headers: headers
    end

    def expect_rejection(&request)
      expect(&request).not_to have_enqueued_mail(PaymentMailer, :confirmation)
      expect(response).to have_http_status(:bad_request)
      expect(payment.reload).to have_attributes(status: "pending", stripe_payment_intent_id: nil)
    end

    it "completes the pending payment and queues one confirmation for a signed checkout" do
      expect { deliver(body, signature: signature_for(body)) }
        .to have_enqueued_mail(PaymentMailer, :confirmation).with(payment).once
      expect(response).to have_http_status(:ok)
      expect(payment.reload).to have_attributes(status: "completed", stripe_payment_intent_id: "pi_local")
    end

    it "rejects a missing signature" do
      expect_rejection { deliver(body) }
    end

    it "rejects a signature from a different secret" do
      expect_rejection { deliver(body, signature: signature_for(body, secret: "wrong-secret")) }
    end

    it "rejects valid JSON changed after signing" do
      signature = signature_for(body)
      expect_rejection { deliver(body.sub("pi_local", "pi_changed"), signature:) }
    end
  end

  describe "POST /webhooks/stripe" do
    context "with invalid signature" do
      it "returns bad request" do
        allow(Stripe::Webhook).to receive(:construct_event)
          .and_raise(Stripe::SignatureVerificationError.new("invalid", "sig"))
        post webhooks_stripe_path,
          params: "{}",
          headers: { "HTTP_STRIPE_SIGNATURE" => "bad_sig" }

        expect(response).to have_http_status(:bad_request)
      end
    end

    context "with checkout.session.completed event" do
      let(:payment) { payments(:pending_payment) }
      let(:event) do
        stripe_event(
          type: "checkout.session.completed",
          data: { id: payment.stripe_checkout_session_id, payment_intent: "pi_new_123" }
        )
      end

      it "marks the payment as completed" do
        post_webhook(event)

        expect(payment.reload.status).to eq("completed")
      end

      it "stores the payment intent id" do
        post_webhook(event)

        expect(payment.reload.stripe_payment_intent_id).to eq("pi_new_123")
      end

      it "sends a confirmation email" do
        expect { post_webhook(event) }
          .to have_enqueued_mail(PaymentMailer, :confirmation)
      end

      it "returns ok" do
        post_webhook(event)

        expect(response).to have_http_status(:ok)
      end
    end

    context "with checkout.session.completed for already completed payment" do
      let(:payment) { payments(:completed_payment) }
      let(:event) do
        stripe_event(
          type: "checkout.session.completed",
          data: { id: payment.stripe_checkout_session_id, payment_intent: "pi_other" }
        )
      end

      it "does not raise an error" do
        post_webhook(event)

        expect(response).to have_http_status(:ok)
      end

      it "does not modify the payment record" do
        original_intent = payment.stripe_payment_intent_id
        post_webhook(event)

        expect(payment.reload.stripe_payment_intent_id).to eq(original_intent)
      end

      it "does not send a confirmation email" do
        expect { post_webhook(event) }
          .not_to have_enqueued_mail(PaymentMailer, :confirmation)
      end
    end

    context "with charge.refunded event" do
      let(:payment) { payments(:completed_payment) }
      let(:event) do
        stripe_event(
          type: "charge.refunded",
          data: { payment_intent: payment.stripe_payment_intent_id, refunded: true }
        )
      end

      it "processes the refund on the payment" do
        post_webhook(event)

        expect(payment.reload.status).to eq("refunded")
      end

      it "sends a refund confirmation email" do
        expect { post_webhook(event) }
          .to have_enqueued_mail(PaymentMailer, :refund_confirmation)
      end

      it "returns ok" do
        post_webhook(event)

        expect(response).to have_http_status(:ok)
      end
    end

    context "with unknown event type" do
      let(:event) { stripe_event(type: "customer.created", data: { id: "cus_123" }) }

      it "returns ok" do
        post_webhook(event)

        expect(response).to have_http_status(:ok)
      end
    end

    context "when payment is not found" do
      let(:event) do
        stripe_event(
          type: "checkout.session.completed",
          data: { id: "cs_nonexistent", payment_intent: "pi_nonexistent" }
        )
      end

      it "returns ok" do
        post_webhook(event)

        expect(response).to have_http_status(:ok)
      end
    end
  end
end
