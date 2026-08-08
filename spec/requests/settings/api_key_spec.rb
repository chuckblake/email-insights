require "rails_helper"

RSpec.describe "Settings::ApiKey", type: :request do
  fixtures :accounts, :users

  let(:user) { users(:regular_user) }

  before { sign_in_as(user) }

  describe "GET /settings/api_key" do
    it "renders the regenerate confirmation modal when a key exists" do
      user.generate_api_key!

      get settings_api_key_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Regenerate API key?")
      expect(response.body).to include("regenerate_api_key_modal")
    end

    it "does not render the regenerate modal without a key" do
      get settings_api_key_path

      expect(response.body).not_to include("regenerate_api_key_modal")
    end
  end

  describe "POST /settings/api_key" do
    it "generates a key and shows it once" do
      post settings_api_key_path

      expect(response).to have_http_status(:ok)
      expect(user.reload.api_key?).to be(true)
      expect(response.body).to include(user.api_key_prefix)
    end
  end

  describe "DELETE /settings/api_key" do
    it "revokes the key" do
      user.generate_api_key!

      delete settings_api_key_path

      expect(user.reload.api_key?).to be(false)
    end
  end
end
