require "rails_helper"

RSpec.describe "AppDemo::Modals", type: :request do
  fixtures :app_demo_messages

  describe "GET /app_demo/modals" do
    it "renders the modals page" do
      get app_demo_modals_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /app_demo/modals" do
    it "creates a message" do
      expect {
        post app_demo_modals_path, params: {
          message: { content: "Modal message" }
        }
      }.to change(AppDemo::Message, :count).by(1)
    end
  end

  describe "PATCH /app_demo/modals/:id" do
    it "updates a message" do
      message = app_demo_messages(:active_message)
      patch app_demo_modal_path(message), params: {
        message: { content: "Updated content" }
      }
      expect(message.reload.content).to eq("Updated content")
    end
  end

  describe "DELETE /app_demo/modals/:id" do
    it "destroys a message" do
      message = app_demo_messages(:archived_message)
      expect {
        delete app_demo_modal_path(message)
      }.to change(AppDemo::Message, :count).by(-1)
    end
  end
end
