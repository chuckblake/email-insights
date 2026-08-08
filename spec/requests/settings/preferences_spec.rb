require "rails_helper"

RSpec.describe "Settings::Preferences", type: :request do
  fixtures :accounts, :users

  describe "GET /settings/preferences" do
    context "as a guest" do
      it "redirects to sign in" do
        get settings_preferences_path
        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a signed-in user" do
      before { sign_in_as(users(:regular_user)) }

      it "returns ok" do
        get settings_preferences_path
        expect(response).to have_http_status(:ok)
      end
    end
  end
end
