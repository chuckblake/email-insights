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

  # Public sign-up ships closed. Examples that need it open say so locally.
  def open_registrations
    allow(Rails.application.config).to receive(:registrations_open).and_return(true)
  end

  def expect_early_access_link(scope = "")
    assert_select "#{scope} a[href=?]".strip, "/#early-access", text: "Get early access"
  end

  def expect_no_registration_links
    assert_select "a[href=?]", new_registration_path, count: 0
    assert_select "form[action=?]", start_registration_path, count: 0
    assert_select "form[action=?]", registration_path, count: 0
  end

  describe "homepage beta capture" do
    [:root_path, :reports_path].each do |path|
      it "offers guests the early-access form on #{path}" do
        get public_send(path)

        expect(response).to have_http_status(:ok)
        assert_select "title", text: /Prospect research for email marketing agencies/
        assert_select "header a[href=?]", "/#sample-pitch"
        assert_select "#sample-pitch" do
          assert_select "h2", text: "Summit Supply"
          assert_select "#pitch-finding", text: /orders over \$75/
          assert_select "#pitch-opener", text: /screenshots/
          assert_select "#pitch-followup", text: /new subscribers/
        end
        assert_select "section#early-access" do
          assert_select "p", text: /pilot waitlist/
          assert_select "form[action=?][method=post]", beta_signups_path do
            assert_select "label[for=beta_signup_email]", text: "Work email"
            assert_select "input#beta_signup_email[type=email][name=?][required]", "beta_signup[email]"
            assert_select "input[type=submit][value=?]", "Get early access →"
          end
        end
        expect_early_access_link("header")
        expect_no_registration_links
      end

      it "offers members the sample on #{path} when nothing is published" do
        sign_in_as(users(:regular_user))
        get public_send(path)

        expect(response).to have_http_status(:ok)
        assert_select "#early-access", count: 0
        assert_select "#sample-pitch", count: 0
        assert_select "main a[href=?]", report_path("summit-supply"), text: "Explore the sample"
      end

      it "offers members the most recently published report on #{path}" do
        # Minimal published rows: only the rendered index reads them.
        week = Date.current.advance(years: 20).beginning_of_week(:monday)
        older = JourneyReport.create!(
          account: accounts(:default_account), brand: "Earlier Store", slug: "earlier-report",
          week_of: week + 1.week, status: :published, published_at: 2.days.ago,
          edition: { title: "Earlier edition", intro: "Earlier report.", event_ids: [], findings: [] }
        )
        latest = JourneyReport.create!(
          account: accounts(:default_account), brand: "Latest Store", slug: "latest-report",
          week_of: week, status: :published, published_at: 1.day.ago,
          edition: { title: "Latest edition", intro: "Latest report.", event_ids: [], findings: [] }
        )
        JourneyReport.create!(
          account: accounts(:default_account), brand: "Future Store", slug: "unpublished-report",
          week_of: week + 2.weeks, status: :draft, edition: {}
        )
        sign_in_as(users(:regular_user))

        get public_send(path)

        assert_select "#early-access", count: 0
        assert_select "main a[href=?]", report_path(latest.slug), text: "Read the latest report"
        assert_select "a[href=?]", report_path(older.slug), text: "Read the latest report", count: 0
      end
    end
  end

  describe "rendered calls to action for guests" do
    it "replaces the report gate's sign-up link" do
      get report_path("summit-supply")

      expect_early_access_link("header")
      expect_early_access_link("main .gate")
      assert_select "main .gate a[href=?]", new_session_path
      expect_no_registration_links
    end

    ["/site/privacy", "/site/terms"].each do |path|
      it "replaces the desktop and mobile header links on #{path}" do
        get path

        expect(response).to have_http_status(:ok)
        expect_early_access_link(".app-header__actions")
        expect_early_access_link(".app-header__mobile-panel")
        expect_no_registration_links
      end
    end

    it "removes the account link from the sign-in form" do
      get new_session_path

      expect(response).to have_http_status(:ok)
      expect_early_access_link("header")
      assert_select "form[action=?]", session_path
      expect_no_registration_links
    end
  end

  describe "with registrations closed (the default)" do
    it "ships closed and not invite-only" do
      expect(Rails.application.config.registrations_open).to be(false)
      expect(Rails.application.config.registrations_invite_only).to be(false)
    end

    it "GET renders the beta page instead of the form" do
      get new_registration_path

      expect(response).to have_http_status(:ok)
      assert_select "main h1", text: "Join the agency pilot"
      expect_early_access_link("main")
      assert_select "main a[href=?]", new_session_path, text: "Sign in"
      assert_select "form[action=?]", registration_path, count: 0
      expect(response.body).not_to match(/paused|check back/i)
    end

    it "POST creates nothing and bounces to sign-in" do
      expect { post registration_path, params: base_params }
        .not_to change { [User.count, Account.count, Session.count] }
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(new_session_path)
    end

    it "POST start creates nothing and bounces to sign-in" do
      expect { post start_registration_path, params: { email_address: "new@example.com" } }
        .not_to change { [User.count, Account.count, Session.count] }
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "with registrations explicitly open" do
    before { open_registrations }

    it "carries a started address once without putting it in the URL" do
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
    before do
      open_registrations
      allow(Rails.cache).to receive(:increment).and_return(11)
    end

    it "POST creates nothing and redirects back with an alert" do
      expect { post registration_path, params: base_params }.not_to change(User, :count)
      expect(flash[:alert]).to eq("Too many attempts. Please try again later.")
    end
  end

  describe "when invite-only" do
    before do
      open_registrations
      allow(Rails.application.config).to receive(:registrations_invite_only).and_return(true)
    end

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
