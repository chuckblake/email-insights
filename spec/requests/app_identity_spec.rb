require "rails_helper"

RSpec.describe "AppIdentity", type: :request do
  describe "GET /up/identity" do
    # Contract relied on by bin/ui-verify-serverup and bin/ui-verify-capture:
    # a 2xx status with a plain-text body that is exactly the app's module
    # name (as derived from `module X` in config/application.rb). The route
    # only exists in development and test (see config/routes.rb).
    it "returns the app module name as plain text" do
      get "/up/identity"

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/plain")
      expect(response.body).to eq(Rails.application.class.module_parent_name)
    end

    it "does not require authentication" do
      get "/up/identity"

      expect(response).to have_http_status(:ok)
    end
  end
end
