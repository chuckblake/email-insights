require "rails_helper"

RSpec.describe "Sessions", type: :request do
  fixtures :accounts, :users

  describe "GET /session/new" do
    it "renders the login form" do
      get new_session_path
      expect(response).to have_http_status(:ok)
    end

    context "as a signed-in user" do
      it "redirects to the homepage" do
        sign_in_as(users(:regular_user))
        get new_session_path
        expect(response).to redirect_to(root_path)
      end
    end
  end

  describe "POST /session" do
    context "with valid credentials" do
      it "creates a session and redirects" do
        post session_path, params: {
          email_address: users(:admin_user).email_address,
          password: "password"
        }
        expect(response).to redirect_to(root_path)
      end

      it "creates a session record" do
        expect {
          post session_path, params: {
            email_address: users(:admin_user).email_address,
            password: "password"
          }
        }.to change(Session, :count).by(1)
      end

      it "records request metadata on the session" do
        post session_path,
          params: {
            email_address: users(:admin_user).email_address,
            password: "password"
          },
          headers: { "User-Agent" => "RSpec Browser" }

        session_record = Session.order(:id).last
        expect(session_record.ip_address).to eq("127.0.0.1")
        expect(session_record.user_agent).to eq("RSpec Browser")
      end
    end

    context "with invalid credentials" do
      it "rejects bad password" do
        post session_path, params: {
          email_address: users(:admin_user).email_address,
          password: "wrong"
        }
        expect(response).to redirect_to(new_session_path)
      end

      it "rejects unknown email" do
        post session_path, params: {
          email_address: "nobody@example.com",
          password: "password"
        }
        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a signed-in user" do
      it "redirects to the homepage without creating a session" do
        sign_in_as(users(:regular_user))
        expect {
          post session_path, params: {
            email_address: users(:admin_user).email_address,
            password: "password"
          }
        }.not_to change(Session, :count)
        expect(response).to redirect_to(root_path)
      end
    end

    context "when rate limited" do
      # The test cache store is :null_store, so Rails' rate_limit never counts
      # up on its own (increment returns nil). The controller's rate limiter
      # captures ActionController::Base.cache_store, which is the Rails.cache
      # instance, so stubbing increment deterministically simulates crossing
      # the threshold — regardless of lazy vs eager (CI) class loading.
      before { allow(Rails.cache).to receive(:increment).and_return(11) }

      it "redirects back with an alert and does not attempt sign-in" do
        expect {
          post session_path, params: {
            email_address: users(:admin_user).email_address,
            password: "password"
          }
        }.not_to change(Session, :count)
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("Too many attempts. Please try again later.")
      end

      it "returns 429 for JSON requests" do
        post session_path,
          params: { email_address: "nobody@example.com", password: "x" },
          as: :json
        expect(response).to have_http_status(:too_many_requests)
      end
    end
  end

  describe "DELETE /session" do
    it "destroys the session and redirects" do
      sign_in_as(users(:admin_user))
      delete session_path
      expect(response).to redirect_to(root_path)
    end
  end

  describe "POST /session/send_magic_link" do
    it "enqueues magic link email for existing user" do
      expect {
        post send_magic_link_session_path, params: {
          email_address: users(:admin_user).email_address
        }
      }.to have_enqueued_mail(MagicLinkMailer, :login_link)
    end

    it "does not error for unknown email" do
      post send_magic_link_session_path, params: {
        email_address: "nobody@example.com"
      }
      expect(response).to have_http_status(:redirect)
    end

    # Anti-enumeration: the response must not reveal whether the email exists.
    it "responds identically for known and unknown emails" do
      post send_magic_link_session_path, params: {
        email_address: users(:admin_user).email_address
      }
      known_redirect = response.redirect_url
      known_notice = flash[:notice]

      post send_magic_link_session_path, params: {
        email_address: "nobody@example.com"
      }
      expect(response.redirect_url).to eq(known_redirect)
      expect(flash[:notice]).to eq(known_notice)
    end

    context "when rate limited" do
      before { allow(Rails.cache).to receive(:increment).and_return(11) }

      it "redirects back with an alert without sending mail" do
        expect {
          post send_magic_link_session_path, params: {
            email_address: users(:admin_user).email_address
          }
        }.not_to have_enqueued_mail(MagicLinkMailer, :login_link)
        expect(flash[:alert]).to eq("Too many attempts. Please try again later.")
      end
    end
  end

  describe "GET /session/magic_login" do
    it "logs in with valid token" do
      user = users(:admin_user)
      token = user.generate_token_for(:magic_link)
      get magic_login_session_path(token: token)
      expect(response).to redirect_to(root_path)
    end

    it "signs a saved user in while registration is closed (the default)" do
      user = users(:regular_user)
      token = user.generate_token_for(:magic_link)
      counts = [User.count, Account.count]

      expect {
        get magic_login_session_path(token: token)
      }.to change { user.sessions.count }.by(1)

      expect(response).to redirect_to(root_path)
      expect([User.count, Account.count]).to eq(counts)
      # Read the signed cookie through the same jar as sign_in_as.
      jar = ActionDispatch::TestRequest.create.cookie_jar
      jar[:session_id] = cookies[:session_id]
      expect(Session.find_by(id: jar.signed[:session_id])&.user).to eq(user)
    end

    it "rejects invalid token" do
      get magic_login_session_path(token: "bad-token")
      expect(response).to redirect_to(new_session_path)
    end

    it "rejects an expired token" do
      token = users(:admin_user).generate_token_for(:magic_link)
      travel_to 16.minutes.from_now do
        get magic_login_session_path(token: token)
        expect(response).to redirect_to(new_session_path)
      end
    end

    it "cannot be replayed after signing in" do
      user = users(:admin_user)
      token = user.generate_token_for(:magic_link)

      get magic_login_session_path(token: token)
      expect(response).to redirect_to(root_path)

      # Logging in created a Session, which invalidates the token payload.
      expect {
        get magic_login_session_path(token: token)
      }.not_to change(Session, :count)
      expect(response).to redirect_to(new_session_path)
    end
  end
end
