require "rails_helper"

RSpec.describe "AppDemo::Variants", type: :request do
  describe "GET /app_demo/variants" do
    it "renders the variants demo page" do
      get app_demo_variants_path
      expect(response).to have_http_status(:ok)
    end

    it "renders the v2 variant when requested" do
      get app_demo_variants_path, params: { vv: "v2" }
      expect(response).to have_http_status(:ok)
    end
  end
end
