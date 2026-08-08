require "rails_helper"

RSpec.describe "Passwords", type: :request do
  fixtures :accounts, :users

  describe "GET /passwords/new" do
    it "renders the reset form" do
      get new_password_path
      expect(response).to have_http_status(:ok)
    end

    context "as a signed-in user" do
      it "redirects to the homepage" do
        sign_in_as(users(:regular_user))
        get new_password_path
        expect(response).to redirect_to(root_path)
      end
    end
  end

  describe "POST /passwords" do
    it "sends reset email for existing user" do
      expect {
        post passwords_path, params: {
          email_address: users(:admin_user).email_address
        }
      }.to have_enqueued_mail(PasswordsMailer, :reset)
      expect(response).to have_http_status(:redirect)
    end

    # Anti-enumeration: the response must not reveal whether the email exists.
    it "responds identically for known and unknown emails" do
      post passwords_path, params: {
        email_address: users(:admin_user).email_address
      }
      known_redirect = response.redirect_url
      known_notice = flash[:notice]

      post passwords_path, params: { email_address: "nobody@example.com" }
      expect(response.redirect_url).to eq(known_redirect)
      expect(flash[:notice]).to eq(known_notice)
    end

    context "when rate limited" do
      # See spec/requests/sessions_spec.rb for why increment is stubbed.
      before { allow(Rails.cache).to receive(:increment).and_return(11) }

      it "redirects back with an alert without sending mail" do
        expect {
          post passwords_path, params: {
            email_address: users(:admin_user).email_address
          }
        }.not_to have_enqueued_mail(PasswordsMailer, :reset)
        expect(flash[:alert]).to eq("Too many attempts. Please try again later.")
      end
    end
  end

  describe "PATCH /passwords/:token" do
    it "updates password with valid token" do
      user = users(:admin_user)
      token = user.generate_token_for(:password_reset)
      patch password_path(token), params: {
        user: {
          password: "newpassword",
          password_confirmation: "newpassword"
        }
      }
      expect(response).to have_http_status(:redirect)
    end
  end
end
