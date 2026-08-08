require "rails_helper"

RSpec.describe "Settings::Billing", type: :request do
  fixtures :accounts, :users, :payments

  describe "GET /settings/billing" do
    context "as a guest" do
      it "redirects to sign in" do
        get settings_billing_path
        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a signed-in user" do
      before { sign_in_as(users(:regular_user)) }

      it "returns ok" do
        get settings_billing_path
        expect(response).to have_http_status(:ok)
      end
    end
  end
end
