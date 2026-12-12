require "rails_helper"

RSpec.describe "Registrations", type: :request do
  fixtures :accounts, :users, :invite_codes

  let(:base_params) do
    {
      registration_form: {
        email_address: "new@example.com",
        first_name: "New",
        last_name: "User",
        password: "password",
        password_confirmation: "password"
      }
    }
  end

  describe "with open registrations (the default)" do
    it "starts on the homepage and carries the address once without putting it in the URL" do
      get root_path
      assert_select "form[action=?][method=post] input[type=email][name=email_address]", start_registration_path

      expect { post start_registration_path, params: { email_address: " new@example.com " } }
        .not_to change(User, :count)
      expect(response).to redirect_to(new_registration_path)
      follow_redirect!
      assert_select "input[type=email][value=?]", "new@example.com"
      get new_registration_path
      assert_select "input[type=email][value=?]", "new@example.com", count: 0

      post registration_path, params: base_params
      expect(response).to redirect_to(report_path("summit-supply"))
    end

    it "offers members a report link in place of the signup form" do
      sign_in_as(users(:regular_user))
      get root_path
      assert_select "form[action=?]", start_registration_path, count: 0
      assert_select "main a[href=?]", report_path("summit-supply")
    end

    it "GET renders the signup form without an invite field" do
      get new_registration_path

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Invite code")
    end

    it "POST creates a user + account and signs in" do
      expect { post registration_path, params: base_params }
        .to change(User, :count).by(1).and change(Account, :count).by(1)

      expect(response).to redirect_to(root_path)
    end

    it "POST re-renders with errors for invalid input" do
      bad = base_params.deep_merge(registration_form: { email_address: "" })

      expect { post registration_path, params: bad }.not_to change(User, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "GET redirects signed-in users to the homepage" do
      sign_in_as(users(:regular_user))
      get new_registration_path

      expect(response).to redirect_to(root_path)
    end

    it "POST creates nothing for signed-in users" do
      sign_in_as(users(:regular_user))

      expect { post registration_path, params: base_params }.not_to change(User, :count)
      expect(response).to redirect_to(root_path)
    end
  end

  describe "when rate limited" do
    # See spec/requests/sessions_spec.rb for why increment is stubbed.
    before { allow(Rails.cache).to receive(:increment).and_return(11) }

    it "POST creates nothing and redirects back with an alert" do
      expect { post registration_path, params: base_params }.not_to change(User, :count)
      expect(flash[:alert]).to eq("Too many attempts. Please try again later.")
    end
  end

  describe "when registrations are closed" do
    before { allow(Rails.application.config).to receive(:registrations_open).and_return(false) }

    it "hides and rejects homepage registration" do
      get root_path
      assert_select "form[action=?]", start_registration_path, count: 0
      post start_registration_path, params: { email_address: "new@example.com" }
      expect(response).to redirect_to(new_session_path)
    end

    it "GET renders the coming-soon page instead of the form" do
      get new_registration_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("coming soon")
    end

    it "POST creates nothing and bounces to sign-in" do
      expect { post registration_path, params: base_params }.not_to change(User, :count)
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "when invite-only" do
    before { allow(Rails.application.config).to receive(:registrations_invite_only).and_return(true) }

    it "GET shows the invite-code field" do
      get new_registration_path

      expect(response.body).to include("Invite code")
    end

    it "POST without a code creates nothing" do
      expect { post registration_path, params: base_params }.not_to change(User, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "POST with a redeemable code creates the user and consumes the code" do
      params = base_params.deep_merge(
        registration_form: { invite_code: invite_codes(:active_code).code }
      )

      expect { post registration_path, params: params }.to change(User, :count).by(1)
      expect(invite_codes(:active_code).reload).to be_consumed
    end

    it "POST with a spent code creates nothing" do
      params = base_params.deep_merge(
        registration_form: { invite_code: invite_codes(:spent_code).code }
      )

      expect { post registration_path, params: params }.not_to change(User, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "POST with an expired code creates nothing" do
      params = base_params.deep_merge(
        registration_form: { invite_code: invite_codes(:expired_code).code }
      )

      expect { post registration_path, params: params }.not_to change(User, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
