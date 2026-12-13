# frozen_string_literal: true

require "system_helper"
require "timeout"

# Independent acceptance coverage, authored before EMA-18 implementation.
# Each example inherits its source checklist criterion through :criterion.
# Public interfaces: the accepted plan's "Acceptance test interfaces" section.
# AuthenticationHelpers, OmniauthHelpers and system_helper provide the existing
# request/OAuth/browser harnesses. No shared support case covers beta capture,
# its counter or concurrent anonymous POSTs, so that setup stays in this file.
# No beta fixture, implementation source inspection or application stub is used.
module Ema18AcceptanceHelpers
  HEADING = "Coming soon — Email Insights Beta"
  DESCRIPTION = "See what your competitors are sending, discover opportunities to improve your campaigns, and catch problems in your own email marketing."
  EMAIL_ERROR = "Enter a valid work email."
  RATE_ERROR = "Too many attempts. Please try again later."
  THANK_YOU = "Thanks — you are on the list."

  def html_document
    Capybara.string(response.body)
  end

  def submit_beta(email, ip: "192.0.2.18")
    post "/beta_signups", params: { beta_signup: { email: email } }, env: { "REMOTE_ADDR" => ip }
  end

  def unrelated_side_effects
    [
      User.count, Account.count, Session.count,
      ActionMailer::Base.deliveries.dup,
      ActiveJob::Base.queue_adapter.enqueued_jobs.deep_dup
    ]
  end

  def without_unrelated_side_effects
    previous = unrelated_side_effects
    yield
    expect(unrelated_side_effects).to eq(previous)
  end

  def expect_editable_beta_form(document, value: nil)
    form = document.find('form[action="/beta_signups"][method="post"]')
    input = form.find('input[type="email"][name="beta_signup[email]"][required]')
    expect(form).to have_field("Work email", type: "email", disabled: false)
    expect(form).to have_no_css('input[name="beta_signup[email]"][readonly]')
    expect(input.value).to eq(value) unless value.nil?
    label = form.find("label", exact_text: "Work email", visible: true)
    expect(input[:id]).to be_present
    expect(label[:for]).to eq(input[:id])
    expect(form).to have_button("Get early access →", disabled: false)
    form
  end

  def expect_no_registration_controls(document)
    destinations = document.all("a[href], form[action]", visible: :all).map do |node|
      URI.parse(node[:href] || node[:action]).path
    end
    expect(destinations.grep(%r{\A/registration(?:/|\z)})).to be_empty
  end

  def expect_authenticated_as(user)
    # Read the signed cookie through the same Rails jar as AuthenticationHelpers.
    jar = ActionDispatch::TestRequest.create.cookie_jar
    jar[:session_id] = cookies[:session_id]
    expect(jar.signed[:session_id]).to be_present
    expect(Session.find_by(id: jar.signed[:session_id])&.user_id).to eq(user.id)

    # A subsequent HTTP request must restore the saved identity from its cookie.
    Current.reset
    get "/"
    expect(response).to have_http_status(:ok)
    expect(html_document).to have_no_css("#early-access")
  end

  def mock_beta_oauth(provider, email:, uid:)
    if provider == "google_oauth2"
      mock_google_oauth(email: email, uid: uid)
    else
      mock_linkedin_oauth(email: email, uid: uid)
    end
  end
end

RSpec.shared_context "EMA-18 acceptance boundary" do
  include Ema18AcceptanceHelpers
  include Capybara::RSpecMatchers

  before do
    # The limiter captures the app's null_store at controller load time.
    # Replace only its counter dependency; use real cache TTL and IP bucketing.
    counting_cache = ActiveSupport::Cache::MemoryStore.new
    allow(Rails.cache).to receive(:increment) do |*arguments, **options|
      counting_cache.increment(*arguments, **options)
    end
  end
end

RSpec.describe "EMA-18 rendered entry points", type: :request, criterion: "EMA-18 AC1" do
  include_context "EMA-18 acceptance boundary"
  fixtures :accounts, :users

  ["/", "/reports"].each do |path|
    describe "GET #{path}" do
      context "as a guest" do
        it "offers the complete labelled early-access form" do
          get path

          expect(response).to have_http_status(:ok)
          section = html_document.find("section#early-access")
          expect(section).to have_css("h1, h2, h3", exact_text: Ema18AcceptanceHelpers::HEADING)
          expect(section).to have_text(Ema18AcceptanceHelpers::DESCRIPTION)
          expect_editable_beta_form(section)
          expect(html_document.find("header")).to have_link("Get early access", href: "/#early-access")
          expect_no_registration_controls(html_document)
        end
      end

      context "as a saved member" do
        before { sign_in_as(users(:regular_user)) }

        it "retains the sample link when no report has been published" do
          expect(JourneyReport.where(status: :published)).to be_empty

          get path

          expect(response).to have_http_status(:ok)
          expect(html_document).to have_no_css("#early-access")
          expect(html_document).to have_link("Explore the sample", href: "/reports/summit-supply")
        end

        it "links to the most recently published report before the sample" do
          # There is no shared public-report fixture/support case. These minimal
          # records exercise only the rendered index; no AI or capture is needed.
          week = Date.current.advance(years: 20).beginning_of_week(:monday)
          older = JourneyReport.create!(
            account: accounts(:default_account), brand: "Earlier Store",
            slug: "ema18-earlier-report", week_of: week + 1.week,
            status: :published, published_at: 2.days.ago,
            edition: { title: "Earlier edition", intro: "Earlier report.", event_ids: [], findings: [] }
          )
          latest = JourneyReport.create!(
            account: accounts(:default_account), brand: "Latest Store",
            slug: "ema18-latest-report", week_of: week,
            status: :published, published_at: 1.day.ago,
            edition: { title: "Latest edition", intro: "Latest report.", event_ids: [], findings: [] }
          )
          JourneyReport.create!(
            account: accounts(:default_account), brand: "Future Store",
            slug: "ema18-unpublished-report", week_of: week + 2.weeks,
            status: :draft, edition: {}
          )

          get path

          expect(response).to have_http_status(:ok)
          expect(html_document).to have_no_css("#early-access")
          expect(html_document).to have_link("Read the latest report", href: "/reports/#{latest.slug}")
          expect(html_document).to have_no_link("Read the latest report", href: "/reports/#{older.slug}")
        end
      end
    end
  end

  describe "GET /reports/summit-supply" do
    context "as a guest" do
      it "offers early access in both the masthead and report gate" do
        get "/reports/summit-supply"

        expect(response).to have_http_status(:ok)
        expect(html_document.find("header")).to have_link("Get early access", href: "/#early-access")
        expect(html_document.find("main")).to have_link("Get early access", href: "/#early-access")
        expect_no_registration_controls(html_document)
      end
    end
  end

  ["/site/privacy", "/site/terms"].each do |path|
    describe "GET #{path}" do
      context "as a guest" do
        it "offers early access in the shared header and removes registration from all rendered navigation" do
          get path

          expect(response).to have_http_status(:ok)
          header = html_document.find("header")
          expect(header).to have_link("Get early access", href: "/#early-access", visible: :all)
          expect_no_registration_controls(html_document)
        end
      end
    end
  end

  describe "GET /session/new" do
    context "as a guest" do
      it "offers early access in the masthead and removes account creation from the sign-in form" do
        get "/session/new"

        expect(response).to have_http_status(:ok)
        expect(html_document.find("header")).to have_link("Get early access", href: "/#early-access")
        expect(html_document).to have_css('form[action="/session"]')
        expect_no_registration_controls(html_document)
      end
    end
  end

  describe "GET /registration/new" do
    context "as a guest" do
      it "returns the beta message with early access and sign-in links" do
        get "/registration/new"

        expect(response).to have_http_status(:ok)
        main = html_document.find("main")
        expect(main).to have_css("h1, h2, h3", exact_text: Ema18AcceptanceHelpers::HEADING)
        expect(main).to have_link("Get early access", href: "/#early-access")
        expect(main).to have_link("Sign in", href: "/session/new")
        expect(main.text).not_to match(/paused|check back/i)
        expect_no_registration_controls(html_document)
      end
    end
  end
end

RSpec.describe "EMA-18 anonymous beta capture", type: :request do
  include_context "EMA-18 acceptance boundary"
  fixtures :accounts, :users

  describe "POST /beta_signups", criterion: "EMA-18 AC2" do
    context "as a guest" do
      it "commits a normalized lead with a secure unique token and no identity or mail effects" do
        freeze_time do
          without_unrelated_side_effects do
            expect { submit_beta(" Person@Example.test ") }.to change(BetaSignup, :count).by(1)
          end

          signup = BetaSignup.find_by!(email: "person@example.test")
          expect(signup.created_at).to eq(Time.current)
          expect(signup.updated_at).to eq(Time.current)
          expect(signup.token).to match(/\A[1-9A-HJ-NP-Za-km-z]{24,}\z/)
          expect(response).to have_http_status(:see_other)
          expect(response).to redirect_to("/beta_signups/#{signup.token}/survey")

          without_unrelated_side_effects do
            expect { submit_beta("another@gmail.com") }.to change(BetaSignup, :count).by(1)
          end
          other = BetaSignup.find_by!(email: "another@gmail.com")
          expect(other.token).not_to eq(signup.token)
          expect(response).to have_http_status(:see_other)
          expect(response).to redirect_to("/beta_signups/#{other.token}/survey")
        end
      end

      it "returns the first saved row unchanged after repeated normalized submissions" do
        submit_beta(" Person@Example.test ")
        expect(response).to have_http_status(:see_other)
        original_location = response.location
        signup = BetaSignup.find_by!(email: "person@example.test")
        original_attributes = signup.attributes

        travel 5.seconds do
          ["PERSON@example.test", " person@example.test "].each do |email|
            without_unrelated_side_effects do
              expect { submit_beta(email) }.not_to change(BetaSignup, :count)
            end
            expect(response).to have_http_status(:see_other)
            expect(response.location).to eq(original_location)
            expect(signup.reload.attributes).to eq(original_attributes)
          end
        end
      end

      it "accepts the 254-character boundary without truncation" do
        email = "#{"a" * 64}@#{"b" * 63}.#{"c" * 63}.#{"d" * 61}"
        expect(email.length).to eq(254)

        without_unrelated_side_effects do
          expect { submit_beta(email) }.to change(BetaSignup, :count).by(1)
        end

        expect(response).to have_http_status(:see_other)
        expect(BetaSignup.find_by!(email: email).email).to eq(email)
      end

      it "accepts only the email and generates its own token" do
        without_unrelated_side_effects do
          expect do
            post "/beta_signups", params: {
              beta_signup: {
                email: "permitted@example.test", token: "visitor-selected-token",
                id: 987654321, created_at: "2000-01-01T00:00:00Z", updated_at: "2000-01-01T00:00:00Z"
              }
            }
          end.to change(BetaSignup, :count).by(1)
        end

        signup = BetaSignup.find_by!(email: "permitted@example.test")
        expect(response).to have_http_status(:see_other)
        expect(signup.token).not_to eq("visitor-selected-token")
        expect(signup.id).not_to eq(987654321)
        expect(signup.created_at).to be > Time.utc(2000)
        expect(signup.updated_at).to be > Time.utc(2000)
        expect(response).to redirect_to("/beta_signups/#{signup.token}/survey")
      end
    end
  end

  describe "POST /beta_signups validation", criterion: "EMA-18 AC3" do
    invalid_cases = {
      "a missing beta_signup parameter" => {},
      "a missing email" => { beta_signup: { unrelated: "value" } },
      "an empty email" => { beta_signup: { email: "" } },
      "a whitespace-only email" => { beta_signup: { email: "   " } },
      "a malformed email" => { beta_signup: { email: "not-an-email" } },
      "a 255-character email" => { beta_signup: { email: "#{"a" * 64}@#{"b" * 63}.#{"c" * 63}.#{"d" * 62}" } }
    }

    context "as a guest" do
      invalid_cases.each do |description, parameters|
        it "returns an editable 422 form for #{description}" do
          without_unrelated_side_effects do
            expect { post "/beta_signups", params: parameters }.not_to change(BetaSignup, :count)
          end

          expect(response).to have_http_status(:unprocessable_content)
          submitted = parameters.dig(:beta_signup, :email)
          # Blank normalization may strip whitespace; invalid nonblank text must
          # remain editable and must never be silently shortened.
          value = submitted.presence unless submitted&.strip&.empty?
          form = expect_editable_beta_form(html_document, value: value)
          expect(form).to have_text(Ema18AcceptanceHelpers::EMAIL_ERROR)
        end
      end

      it "counts invalid and duplicate attempts, separates IPs and expires 60 seconds after the first attempt" do
        first_attempt = Time.current.change(usec: 0)
        attempts = ["rate@example.test"] + Array.new(9) { |index| index.even? ? " RATE@EXAMPLE.TEST " : "invalid" }

        attempts.each_with_index do |email, index|
          travel_to(first_attempt + index * 6.seconds) do
            without_unrelated_side_effects do
              expect { submit_beta(email) }.to change(BetaSignup, :count).by(index.zero? ? 1 : 0)
            end
            expected_status = email == "invalid" ? :unprocessable_content : :see_other
            expect(response).to have_http_status(expected_status)
          end
        end

        travel_to(first_attempt + 59.seconds) do
          without_unrelated_side_effects do
            expect { submit_beta("blocked@example.test") }.not_to change(BetaSignup, :count)
          end
          expect(response).to have_http_status(:too_many_requests)
          expect_editable_beta_form(html_document, value: "blocked@example.test")
          expect(html_document).to have_text(Ema18AcceptanceHelpers::RATE_ERROR)

          without_unrelated_side_effects do
            expect { submit_beta("other-ip@example.test", ip: "192.0.2.19") }.to change(BetaSignup, :count).by(1)
          end
          expect(response).to have_http_status(:see_other)
        end

        travel_to(first_attempt + 60.seconds) do
          without_unrelated_side_effects do
            expect { submit_beta("after-window@example.test") }.to change(BetaSignup, :count).by(1)
          end
          expect(response).to have_http_status(:see_other)
        end
      end

      it "allows correction and resubmission from the validation form" do
        submit_beta("incorrect")
        expect(response).to have_http_status(:unprocessable_content)
        expect_editable_beta_form(html_document, value: "incorrect")

        expect { submit_beta("corrected@example.test") }.to change(BetaSignup, :count).by(1)

        signup = BetaSignup.find_by!(email: "corrected@example.test")
        expect(response).to have_http_status(:see_other)
        expect(response).to redirect_to("/beta_signups/#{signup.token}/survey")
      end
    end
  end

  describe "GET /beta_signups/:token/survey", criterion: "EMA-18 AC4" do
    context "as a guest" do
      it "shows only the thank-you placeholder in main and never writes on GET or refresh" do
        submit_beta("private-lead@example.test")
        expect(response).to have_http_status(:see_other)
        signup = BetaSignup.find_by!(email: "private-lead@example.test")
        original_attributes = signup.attributes

        2.times do
          without_unrelated_side_effects do
            expect { get "/beta_signups/#{signup.token}/survey" }.not_to change(BetaSignup, :count)
          end
          expect(response).to have_http_status(:ok)
          main = html_document.find("main")
          expect(main.text.squish).to eq(Ema18AcceptanceHelpers::THANK_YOU)
          expect(main).to have_no_css("form, input, textarea, select")
          expect(response.body).not_to include(signup.email)
          expect(signup.reload.attributes).to eq(original_attributes)
        end

        # A placeholder token is reusable and does not expire like a login link.
        travel 1.year do
          get "/beta_signups/#{signup.token}/survey"
          expect(response).to have_http_status(:ok)
          expect(html_document.find("main").text.squish).to eq(Ema18AcceptanceHelpers::THANK_YOU)
        end
      end

      it "returns 404 for an unknown token and for a numeric row ID" do
        signup = BetaSignup.capture("token-lookup@example.test")

        ["unknown-beta-token", signup.id.to_s].each do |locator|
          without_unrelated_side_effects do
            expect do
              get "/beta_signups/#{locator}/survey", env: { "action_dispatch.show_exceptions" => :rescuable }
            end.not_to change(BetaSignup, :count)
          end
          expect(response).to have_http_status(:not_found)
          expect(response.body).not_to include(signup.email)
        end
      end

      it "grants neither a signed-in identity nor sample-report membership" do
        submit_beta("anonymous@example.test")
        follow_redirect!
        expect(response).to have_http_status(:ok)

        get "/"
        expect(html_document).to have_css("#early-access")
        get "/reports/summit-supply"
        expect(html_document.find("main")).to have_link("Get early access", href: "/#early-access")
      end
    end
  end
end

RSpec.describe "EMA-18 overlapping submissions", type: :request, criterion: "EMA-18 AC2" do
  include_context "EMA-18 acceptance boundary"

  # Only this group disables fixture transactions. Each worker owns a database
  # connection and a separate HTTP session, and only example-owned rows are removed.
  self.use_transactional_tests = false

  describe "POST /beta_signups" do
    context "as simultaneous guests" do
      it "commits one row and returns the same token URL to both requests", aggregate_failures: false do
        email = "overlap-#{SecureRandom.hex(10)}@example.test"
        expect(BetaSignup.where(email: email)).to be_empty
        arrived = Queue.new
        proceed = Queue.new
        workers = []
        previous_effects = unrelated_side_effects
        previous_count = BetaSignup.count

        begin
          # Hold both requests at Rails' public request-start notification, so
          # their server processing overlaps without stubbing application code.
          arrival = lambda do |_name, _started, _finished, _event_id, payload|
            next unless payload[:method] == "POST" && payload[:path] == "/beta_signups"

            arrived << true
            proceed.pop
          end

          results = ActiveSupport::Notifications.subscribed(arrival, "start_processing.action_controller") do
            [email, " #{email.upcase} "].each do |submitted|
              workers << Thread.new do
                ActiveRecord::Base.connection_pool.with_connection do
                  client = ActionDispatch::Integration::Session.new(Rails.application)
                  client.post "/beta_signups", params: { beta_signup: { email: submitted } },
                    env: { "REMOTE_ADDR" => "192.0.2.20" }
                  client.response
                ensure
                  Current.reset
                end
              end
            end

            Timeout.timeout(10) do
              2.times { arrived.pop }
              2.times { proceed << true }
              workers.map(&:value)
            end
          end

          # This connection can see the winner after both HTTP responses return.
          signup = BetaSignup.find_by!(email: email)
          expect(BetaSignup.count).to eq(previous_count + 1)
          results.each do |result|
            expect(result).to have_http_status(:see_other)
            expect(URI.parse(result.location).path).to eq("/beta_signups/#{signup.token}/survey")
          end
          expect(unrelated_side_effects).to eq(previous_effects)
          original_attributes = signup.attributes

          travel 5.seconds do
            expect { submit_beta(email.upcase) }.not_to change(BetaSignup, :count)
            expect(response).to have_http_status(:see_other)
            expect(response).to redirect_to("/beta_signups/#{signup.token}/survey")
            expect(signup.reload.attributes).to eq(original_attributes)
          end
        ensure
          workers.each { |worker| worker.kill if worker.alive? }
          workers.each do |worker|
            worker.join(2)
          rescue StandardError
            # A failed worker must not prevent cleanup of this example's row.
          end
          BetaSignup.where(email: email).each(&:destroy!)
        end
      end
    end
  end
end

RSpec.describe "EMA-18 closed registration and retained sign-in", type: :request, criterion: "EMA-18 AC5" do
  include_context "EMA-18 acceptance boundary"
  fixtures :accounts, :users, :connected_services

  describe "default registration configuration" do
    it "ships public registration closed without changing invite-only mode" do
      expect(Rails.application.config.registrations_open).to be(false)
      expect(Rails.application.config.registrations_invite_only).to be(false)
    end
  end

  ["/registration", "/registration/start"].each do |path|
    describe "POST #{path}" do
      context "as a guest" do
        it "redirects to sign-in without creating an account, user or authentication session" do
          identity_counts = [User.count, Account.count, Session.count, ConnectedService.count]

          post path, params: {
            email_address: "closed@example.test",
            user: {
              email_address: "closed@example.test", first_name: "Closed", last_name: "Visitor",
              password: "password", password_confirmation: "password", accept_terms: "1"
            }
          }

          expect(response).to have_http_status(:found)
          expect(response).to redirect_to("/session/new")
          expect([User.count, Account.count, Session.count, ConnectedService.count]).to eq(identity_counts)
        end
      end
    end
  end

  ["google_oauth2", "linkedin"].each do |provider|
    describe "GET /auth/#{provider}/callback" do
      context "as a guest" do
        it "rejects a new OAuth identity without creating any authentication records" do
          mock_beta_oauth(provider, email: "new-#{provider}@example.test", uid: "ema18-new-#{provider}")
          identity_counts = [User.count, Account.count, ConnectedService.count, Session.count]

          get "/auth/#{provider}/callback"

          expect(response).to have_http_status(:found)
          expect(response).to redirect_to("/session/new")
          expect([User.count, Account.count, ConnectedService.count, Session.count]).to eq(identity_counts)
        end

        it "authenticates the user of an already linked service" do
          service = connected_services(provider == "google_oauth2" ? :google_connection : :linkedin_connection)
          user = service.user
          mock_beta_oauth(provider, email: user.email_address, uid: service.uid)
          identity_counts = [User.count, Account.count, ConnectedService.count]

          expect { get "/auth/#{provider}/callback" }.to change { user.sessions.count }.by(1)

          expect(response).to have_http_status(:found)
          expect([User.count, Account.count, ConnectedService.count]).to eq(identity_counts)
          expect_authenticated_as(user)
        end

        it "links and authenticates the saved matching-email user without creating an account" do
          user = users(:other_account_user)
          uid = "ema18-matching-#{provider}"
          mock_beta_oauth(provider, email: user.email_address, uid: uid)
          identity_counts = [User.count, Account.count]

          expect do
            expect { get "/auth/#{provider}/callback" }.to change { user.sessions.count }.by(1)
          end.to change(ConnectedService, :count).by(1)

          expect(response).to have_http_status(:found)
          expect([User.count, Account.count]).to eq(identity_counts)
          expect(ConnectedService.find_by!(provider: provider, uid: uid).user_id).to eq(user.id)
          expect_authenticated_as(user)
        end
      end
    end
  end

  describe "POST /session" do
    context "as a saved password user" do
      it "authenticates while registration is closed" do
        user = users(:regular_user)
        identity_counts = [User.count, Account.count]

        expect do
          post "/session", params: { email_address: user.email_address, password: "password" }
        end.to change { user.sessions.count }.by(1)

        expect(response).to have_http_status(:found)
        expect([User.count, Account.count]).to eq(identity_counts)
        expect_authenticated_as(user)
      end
    end
  end

  describe "GET /session/magic_login" do
    context "as a saved magic-link user" do
      it "authenticates while registration is closed" do
        user = users(:regular_user)
        token = user.generate_token_for(:magic_link)
        identity_counts = [User.count, Account.count]

        expect do
          get "/session/magic_login", params: { token: token }
        end.to change { user.sessions.count }.by(1)

        expect(response).to have_http_status(:found)
        expect([User.count, Account.count]).to eq(identity_counts)
        expect_authenticated_as(user)
      end
    end
  end
end

RSpec.describe "EMA-18 early-access form journey", type: :system, driver: :rack_test, criterion: "EMA-18 AC1, AC2, AC4" do
  include_context "EMA-18 acceptance boundary"

  it "submits the labelled email form and reaches a refresh-safe thank-you placeholder" do
    visit "/"
    expect(page).to have_css("section#early-access")

    within("#early-access") do
      expect(page).to have_text(Ema18AcceptanceHelpers::HEADING)
      fill_in "Work email", with: "browser@example.test"
      expect { click_button "Get early access →" }.to change(BetaSignup, :count).by(1)
    end

    signup = BetaSignup.find_by!(email: "browser@example.test")
    expect(page).to have_current_path("/beta_signups/#{signup.token}/survey")
    expect(page.find("main").text.squish).to eq(Ema18AcceptanceHelpers::THANK_YOU)
    expect { page.refresh }.not_to change(BetaSignup, :count)
    expect(page.find("main").text.squish).to eq(Ema18AcceptanceHelpers::THANK_YOU)
  end
end
