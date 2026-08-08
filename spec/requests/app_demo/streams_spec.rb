require "rails_helper"

RSpec.describe "AppDemo::Streams", type: :request do
  fixtures :app_demo_messages

  describe "GET /app_demo/streams" do
    it "renders the streams page" do
      get app_demo_streams_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /app_demo/streams" do
    context "with valid params" do
      it "creates a message" do
        expect {
          post app_demo_streams_path, params: {
            app_demo_message: { content: "Hello stream", author: "tester" }
          }
        }.to change(AppDemo::Message, :count).by(1)
      end
    end

    context "with invalid params" do
      it "rejects blank content" do
        expect {
          post app_demo_streams_path, params: {
            app_demo_message: { content: "", author: "tester" }
          }
        }.not_to change(AppDemo::Message, :count)
      end
    end
  end

  describe "DELETE /app_demo/streams/:id" do
    it "destroys a message" do
      message = app_demo_messages(:active_message)
      expect {
        delete app_demo_stream_path(message)
      }.to change(AppDemo::Message, :count).by(-1)
    end
  end
end
