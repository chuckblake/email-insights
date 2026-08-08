require "rails_helper"

RSpec.describe "AppDemo::Tables", type: :request do
  fixtures :app_demo_messages

  describe "GET /app_demo/tables" do
    it "renders the tables page" do
      get app_demo_tables_path
      expect(response).to have_http_status(:ok)
    end

    it "supports sorting" do
      get app_demo_tables_path, params: { sort: "author", direction: "asc" }
      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /app_demo/tables/bulk_action" do
    it "deletes selected messages" do
      ids = [
        app_demo_messages(:archived_message).id,
        app_demo_messages(:failed_message).id
      ]
      expect {
        post bulk_action_app_demo_tables_path, params: { ids: ids }
      }.to change(AppDemo::Message, :count).by(-2)
    end
  end
end
