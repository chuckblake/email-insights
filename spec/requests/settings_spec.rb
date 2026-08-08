require "rails_helper"

RSpec.describe "Settings", type: :request do
  fixtures :accounts, :users

  before { sign_in_as(users(:regular_user)) }

  describe "GET /settings/general" do
    it "renders settings page" do
      get settings_general_path
      expect(response).to have_http_status(:ok)
    end

    it "renders the AppFormBuilder labeled fields" do
      get settings_general_path
      expect(response.body).to include('for="user_first_name"')
      expect(response.body).to include('for="user_last_name"')
      expect(response.body).to include("block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1")
    end
  end

  describe "PATCH /settings/general" do
    it "updates the user profile" do
      patch settings_general_path, params: {
        user: { first_name: "Updated", last_name: "Name" }
      }
      expect(users(:regular_user).reload.first_name).to eq("Updated")
    end

    it "renders inline validation errors next to the field" do
      patch settings_general_path, params: {
        user: { first_name: "", last_name: "Name" }
      }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("First name can&#39;t be blank")
    end
  end

  context "unauthenticated" do
    before { sign_out }

    it "redirects to login" do
      get settings_general_path
      expect(response).to redirect_to(new_session_path)
    end
  end
end
