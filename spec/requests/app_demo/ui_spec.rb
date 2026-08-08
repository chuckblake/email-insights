require "rails_helper"

RSpec.describe "AppDemo::Ui", type: :request do
  describe "GET /app_demo/ui" do
    it "renders the UI kit demo page" do
      get app_demo_ui_path
      expect(response).to have_http_status(:ok)
    end
  end
end
