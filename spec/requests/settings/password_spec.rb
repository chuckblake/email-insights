require "rails_helper"

RSpec.describe "Settings::Password", type: :request do
  fixtures :accounts, :users, :connected_services

  describe "GET /settings/password" do
    context "as a guest" do
      it "redirects to sign in" do
        get settings_password_path
        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a signed-in user" do
      before { sign_in_as(users(:regular_user)) }

      it "returns ok" do
        get settings_password_path
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "PATCH /settings/password" do
    context "as a non-OAuth user" do
      before { sign_in_as(users(:other_account_user)) }

      it "updates password with correct current password" do
        patch settings_password_path, params: {
          current_password: "password",
          user: { password: "new_password123", password_confirmation: "new_password123" }
        }
        expect(response).to redirect_to(settings_password_path)
        expect(users(:other_account_user).reload.authenticate("new_password123")).to be_truthy
      end

      it "rejects incorrect current password" do
        patch settings_password_path, params: {
          current_password: "wrong_password",
          user: { password: "new_password123", password_confirmation: "new_password123" }
        }
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "rejects mismatched password confirmation" do
        patch settings_password_path, params: {
          current_password: "password",
          user: { password: "new_password123", password_confirmation: "different_password" }
        }
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context "as an OAuth user" do
      before { sign_in_as(users(:regular_user)) }

      it "sets password without requiring current password" do
        patch settings_password_path, params: {
          user: { password: "new_password123", password_confirmation: "new_password123" }
        }
        expect(response).to redirect_to(settings_password_path)
        expect(users(:regular_user).reload.authenticate("new_password123")).to be_truthy
      end
    end
  end
end
