require "rails_helper"

RSpec.describe "AppDemo::Jobs", type: :request do
  describe "GET /app_demo/jobs" do
    it "renders the jobs page" do
      get app_demo_jobs_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /app_demo/jobs" do
    it "enqueues a SlowTaskJob" do
      expect {
        post app_demo_jobs_path
      }.to have_enqueued_job(AppDemo::SlowTaskJob)
    end
  end

  describe "POST /app_demo/jobs/redirect_demo" do
    it "enqueues a RedirectJob" do
      expect {
        post redirect_demo_app_demo_jobs_path
      }.to have_enqueued_job(AppDemo::RedirectJob)
    end
  end
end
