require "rails_helper"

RSpec.describe "AppDemo::Forms", type: :request do
  describe "GET /app_demo/forms" do
    it "renders the forms demo page" do
      get app_demo_forms_path
      expect(response).to have_http_status(:ok)
    end
  end
end
