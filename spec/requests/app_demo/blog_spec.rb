require "rails_helper"

RSpec.describe "AppDemo::Blog", type: :request do
  describe "GET /app_demo/blog" do
    it "renders the blog demo page" do
      get app_demo_blog_index_path
      expect(response).to have_http_status(:ok)
    end
  end
end
