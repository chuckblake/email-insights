require "rails_helper"

RSpec.describe "AppDemo::Dashboard", type: :request do
  describe "GET /app_demo" do
    it "renders the demo dashboard" do
      get app_demo_root_path
      expect(response).to have_http_status(:ok)
    end
  end
end
