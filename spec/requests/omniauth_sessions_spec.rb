require "rails_helper"

RSpec.describe "OmniAuth Sessions", type: :request do
  fixtures :accounts, :users, :connected_services

  describe "GET /auth/google_oauth2/callback" do
    context "new user via Google" do
      before { mock_google_oauth(email: "brand_new@example.com") }

      it "creates a user and connected service" do
        expect {
          get "/auth/google_oauth2/callback"
        }.to change(User, :count).by(1)
          .and change(ConnectedService, :count).by(1)
      end

      it "redirects to root" do
        get "/auth/google_oauth2/callback"
        expect(response).to redirect_to(root_path)
      end
    end

    context "existing user with connected service" do
      before do
        user = users(:regular_user)
        service = connected_services(:google_connection)
        mock_google_oauth(email: user.email_address, uid: service.uid)
      end

      it "signs in without creating records" do
        expect {
          get "/auth/google_oauth2/callback"
        }.not_to change(User, :count)
      end
    end

    context "existing user by email, no connected service" do
      before do
        mock_google_oauth(email: users(:admin_user).email_address, uid: "new-google-uid")
      end

      it "links the OAuth provider to existing user" do
        expect {
          get "/auth/google_oauth2/callback"
        }.to change(ConnectedService, :count).by(1)
      end
    end
  end

  describe "GET /auth/linkedin/callback" do
    before { mock_linkedin_oauth(email: "linkedin_new@example.com") }

    it "creates a user via LinkedIn" do
      expect {
        get "/auth/linkedin/callback"
      }.to change(User, :count).by(1)
    end
  end

  describe "OAuth failure" do
    before { mock_oauth_failure }

    it "redirects to login with error" do
      get "/auth/failure"
      expect(response).to redirect_to(new_session_path)
    end
  end
end
