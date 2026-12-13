require "rails_helper"

RSpec.describe "OmniAuth Sessions", type: :request do
  fixtures :accounts, :users, :connected_services

  # Reads the signed session cookie through the same jar as sign_in_as.
  def signed_in_user
    jar = ActionDispatch::TestRequest.create.cookie_jar
    jar[:session_id] = cookies[:session_id]
    Session.find_by(id: jar.signed[:session_id])&.user
  end

  def identity_counts
    [User.count, Account.count, ConnectedService.count, Session.count]
  end

  describe "GET /auth/google_oauth2/callback" do
    context "new user via Google while registrations are closed (the default)" do
      before { mock_google_oauth(email: "brand_new@example.com") }

      it "creates no user, account, connected service or session and bounces to sign-in" do
        expect { get "/auth/google_oauth2/callback" }.not_to change { identity_counts }

        expect(response).to redirect_to(new_session_path)
        expect(signed_in_user).to be_nil
      end
    end

    context "new user via Google with registrations explicitly open" do
      before do
        allow(Rails.application.config).to receive(:registrations_open).and_return(true)
        mock_google_oauth(email: "brand_new@example.com")
      end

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
      let(:user) { users(:regular_user) }

      before { mock_google_oauth(email: user.email_address, uid: connected_services(:google_connection).uid) }

      it "signs that user in without creating records" do
        counts = [User.count, Account.count, ConnectedService.count]

        expect {
          get "/auth/google_oauth2/callback"
        }.to change { user.sessions.count }.by(1)

        expect([User.count, Account.count, ConnectedService.count]).to eq(counts)
        expect(response).to redirect_to(root_path)
        expect(signed_in_user).to eq(user)
      end
    end

    context "existing user by email, no connected service" do
      let(:user) { users(:admin_user) }

      before { mock_google_oauth(email: user.email_address, uid: "new-google-uid") }

      it "links the OAuth provider to the existing user and signs them in" do
        counts = [User.count, Account.count]

        expect {
          get "/auth/google_oauth2/callback"
        }.to change(ConnectedService, :count).by(1)
          .and change { user.sessions.count }.by(1)

        expect([User.count, Account.count]).to eq(counts)
        expect(ConnectedService.find_by!(provider: "google_oauth2", uid: "new-google-uid").user).to eq(user)
        expect(response).to redirect_to(root_path)
        expect(signed_in_user).to eq(user)
      end
    end
  end

  describe "GET /auth/linkedin/callback" do
    it "creates no user, account, connected service or session while registrations are closed" do
      mock_linkedin_oauth(email: "linkedin_new@example.com")

      expect { get "/auth/linkedin/callback" }.not_to change { identity_counts }

      expect(response).to redirect_to(new_session_path)
      expect(signed_in_user).to be_nil
    end

    it "signs in the user of an already linked service" do
      service = connected_services(:linkedin_connection)
      user = service.user
      mock_linkedin_oauth(email: user.email_address, uid: service.uid)
      counts = [User.count, Account.count, ConnectedService.count]

      expect { get "/auth/linkedin/callback" }.to change { user.sessions.count }.by(1)

      expect([User.count, Account.count, ConnectedService.count]).to eq(counts)
      expect(response).to redirect_to(root_path)
      expect(signed_in_user).to eq(user)
    end

    it "links and signs in the saved user with a matching email" do
      user = users(:other_account_user)
      mock_linkedin_oauth(email: user.email_address, uid: "new-linkedin-uid")
      counts = [User.count, Account.count]

      expect {
        get "/auth/linkedin/callback"
      }.to change(ConnectedService, :count).by(1)
        .and change { user.sessions.count }.by(1)

      expect([User.count, Account.count]).to eq(counts)
      expect(ConnectedService.find_by!(provider: "linkedin", uid: "new-linkedin-uid").user).to eq(user)
      expect(signed_in_user).to eq(user)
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
