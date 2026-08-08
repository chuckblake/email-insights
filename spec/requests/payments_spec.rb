require "rails_helper"

RSpec.describe "Payments", type: :request do
  fixtures :accounts, :users, :payments

  describe "GET /payments/new" do
    context "as a guest" do
      it "redirects to sign in" do
        get new_payment_path

        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a signed-in user" do
      it "returns ok" do
        sign_in_as(users(:regular_user))
        get new_payment_path

        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "POST /payments" do
    context "as a guest" do
      it "redirects to sign in" do
        post payments_path

        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a signed-in user" do
      let(:user) { users(:regular_user) }
      let(:checkout_url) { "https://checkout.stripe.com/c/pay/cs_test_123" }
      let(:mock_session) { OpenStruct.new(url: checkout_url) }

      before { sign_in_as(user) }

      it "creates a Stripe checkout session and redirects" do
        service = instance_double(StripeCheckoutService, create_session: mock_session)
        allow(StripeCheckoutService).to receive(:new).and_return(service)

        post payments_path

        expect(response).to redirect_to(checkout_url)
      end

      it "redirects back with alert on Stripe error" do
        service = instance_double(StripeCheckoutService)
        allow(StripeCheckoutService).to receive(:new).and_return(service)
        allow(service).to receive(:create_session).and_raise(Stripe::StripeError.new("Card declined"))

        post payments_path

        expect(response).to redirect_to(new_payment_path)
        expect(flash[:alert]).to include("Card declined")
      end
    end
  end

  describe "GET /payments/success" do
    context "as a signed-in user" do
      let(:user) { users(:admin_user) }
      let(:payment) { payments(:pending_payment) }

      before { sign_in_as(user) }

      it "returns ok" do
        get success_payments_path

        expect(response).to have_http_status(:ok)
      end

      it "activates a pending payment when session_id is present" do
        mock_session = OpenStruct.new(
          payment_status: "paid",
          payment_intent: "pi_activated_123"
        )
        allow(Stripe::Checkout::Session).to receive(:retrieve)
          .with(payment.stripe_checkout_session_id)
          .and_return(mock_session)

        get success_payments_path(session_id: payment.stripe_checkout_session_id)

        expect(payment.reload.status).to eq("completed")
      end
    end
  end

  describe "GET /payments/cancel" do
    context "as a guest" do
      it "redirects to sign in" do
        get cancel_payments_path

        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a signed-in user" do
      it "returns ok" do
        sign_in_as(users(:regular_user))
        get cancel_payments_path

        expect(response).to have_http_status(:ok)
      end
    end
  end
end
