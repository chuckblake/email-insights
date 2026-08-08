require "rails_helper"

RSpec.describe "Settings::Account", type: :request do
  fixtures :accounts, :users

  describe "GET /settings/account" do
    context "as a guest" do
      it "redirects to sign in" do
        get settings_account_path
        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a signed-in user" do
      before { sign_in_as(users(:regular_user)) }

      it "returns ok" do
        get settings_account_path
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "PATCH /settings/account" do
    before { sign_in_as(users(:regular_user)) }

    it "updates the account name" do
      patch settings_account_path, params: {
        account: { name: "New Company Name" }
      }
      expect(users(:regular_user).account.reload.name).to eq("New Company Name")
    end

    it "rejects a blank name" do
      patch settings_account_path, params: {
        account: { name: "" }
      }
      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
