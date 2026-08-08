require "rails_helper"

RSpec.describe "AppDemo::Notifications", type: :request do
  describe "GET /app_demo/notifications" do
    it "renders the notifications page" do
      get app_demo_notifications_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /app_demo/notifications" do
    it "sets a flash notice and redirects" do
      post app_demo_notifications_path, params: { variant: "notice" }
      expect(response).to have_http_status(:redirect)
      expect(flash[:notice]).to be_present
    end

    it "sets a flash alert and redirects" do
      post app_demo_notifications_path, params: { variant: "alert" }
      expect(response).to have_http_status(:redirect)
      expect(flash[:alert]).to be_present
    end

    it "enqueues a delayed notification job for broadcast_toast" do
      expect {
        post app_demo_notifications_path, params: { variant: "broadcast_toast" }
      }.to have_enqueued_job(AppDemo::DelayedNotificationJob)
    end
  end
end
