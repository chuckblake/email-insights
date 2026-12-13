# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Beta signups", type: :request do
  include ActiveJob::TestHelper
  fixtures :accounts, :users

  let(:longest_email) { "#{"a" * 64}@#{"b" * 63}.#{"c" * 63}.#{"d" * 61}" }

  def submit(email, ip: "192.0.2.1")
    post beta_signups_path, params: { beta_signup: { email: email } }, env: { "REMOTE_ADDR" => ip }
  end

  def identity_counts
    [User.count, Account.count, Session.count]
  end

  def survey_path_for(signup)
    "/beta_signups/#{signup.token}/survey"
  end

  def expect_beta_form(value: nil)
    assert_select "form[action=?][method=post]", beta_signups_path do
      assert_select "label[for=beta_signup_email]", text: "Work email"
      assert_select "input#beta_signup_email[type=email][name=?][required]", "beta_signup[email]" do |inputs|
        expect(inputs.first["value"]).to eq(value) if value
      end
      assert_select "input[type=submit][value=?]", "Get early access →"
    end
  end

  describe "POST /beta_signups" do
    it "saves one normalized row and redirects to its survey URL without identity or mail side effects" do
      before = identity_counts

      freeze_time do
        assert_no_enqueued_jobs do
          expect { submit(" Person@Example.test ") }.to change(BetaSignup, :count).by(1)
        end

        signup = BetaSignup.find_by!(email: "person@example.test")
        expect(response).to have_http_status(:see_other)
        expect(response).to redirect_to(survey_path_for(signup))
        expect(signup.token).to match(/\A[[:alnum:]]{24}\z/)
        expect(signup.created_at).to eq(Time.current)
        expect(signup.updated_at).to eq(Time.current)
      end
      expect(identity_counts).to eq(before)
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "creates no user, account or authentication session and grants no member access" do
      before = identity_counts

      submit("lead@example.test")

      expect(response).to have_http_status(:see_other)
      expect(identity_counts).to eq(before)
      expect(cookies[:session_id]).to be_blank

      follow_redirect!
      expect(response).to have_http_status(:ok)
      get root_path
      assert_select "#early-access"
      get report_path("summit-supply")
      assert_select ".gate a[href=?]", "/#early-access", text: "Get early access"
    end

    it "gives two different emails different tokens" do
      submit("first@example.test")
      first = response.location
      submit("second@example.test")

      expect(response.location).not_to eq(first)
      expect(BetaSignup.find_by!(email: "first@example.test").token)
        .not_to eq(BetaSignup.find_by!(email: "second@example.test").token)
    end

    it "accepts only the email" do
      post beta_signups_path, params: { beta_signup: {
        email: "only@example.test", token: "chosen", id: 424_242,
        created_at: "2000-01-01T00:00:00Z", updated_at: "2000-01-01T00:00:00Z"
      } }

      signup = BetaSignup.find_by!(email: "only@example.test")
      expect(signup.token).not_to eq("chosen")
      expect(signup.id).not_to eq(424_242)
      expect(signup.created_at).to be > Time.utc(2000)
      expect(signup.updated_at).to be > Time.utc(2000)
      expect(response).to redirect_to(survey_path_for(signup))
    end

    it "accepts the 254-character boundary without truncation" do
      expect { submit(longest_email) }.to change(BetaSignup, :count).by(1)

      expect(response).to have_http_status(:see_other)
      expect(BetaSignup.find_by!(email: longest_email).email.length).to eq(254)
    end

    it "returns the same URL for a repeated normalized email without changing the saved row" do
      submit(" Person@Example.test ")
      location = response.location
      signup = BetaSignup.find_by!(email: "person@example.test")
      saved = signup.attributes

      travel 5.seconds do
        before = identity_counts

        expect { submit("PERSON@example.test") }.not_to change(BetaSignup, :count)

        expect(response).to have_http_status(:see_other)
        expect(response.location).to eq(location)
        expect(signup.reload.attributes).to eq(saved)
        expect(identity_counts).to eq(before)
      end
    end
  end

  describe "POST /beta_signups with an invalid email" do
    too_long = "#{"a" * 64}@#{"b" * 63}.#{"c" * 63}.#{"d" * 62}"

    {
      "a missing beta_signup parameter" => [{}, nil],
      "a missing email key" => [{ beta_signup: { other: "x" } }, nil],
      "a string beta_signup parameter" => [{ beta_signup: "person@example.test" }, nil],
      "an empty email" => [{ beta_signup: { email: "" } }, nil],
      "a whitespace-only email" => [{ beta_signup: { email: "   " } }, nil],
      "a malformed email" => [{ beta_signup: { email: "not-an-email" } }, "not-an-email"],
      "a 255-character email" => [{ beta_signup: { email: too_long } }, too_long]
    }.each do |description, (parameters, value)|
      it "returns 422 with the editable form and inline error for #{description}" do
        before = identity_counts

        expect { post beta_signups_path, params: parameters }.not_to change(BetaSignup, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(identity_counts).to eq(before)
        expect_beta_form(value: value)
        assert_select "form p", text: /Enter a valid work email\./
      end
    end

    it "lets the visitor correct the email and resubmit" do
      submit("incorrect")
      expect(response).to have_http_status(:unprocessable_content)
      expect_beta_form(value: "incorrect")

      expect { submit("corrected@example.test") }.to change(BetaSignup, :count).by(1)

      expect(response).to redirect_to(survey_path_for(BetaSignup.find_by!(email: "corrected@example.test")))
    end
  end

  describe "POST /beta_signups rate limit" do
    # The limiter captured the test null_store, which counts nothing. Back its
    # increment with a local MemoryStore so expiry and IP buckets are real.
    before do
      counter = ActiveSupport::Cache::MemoryStore.new
      allow(Rails.cache).to receive(:increment) { |*args, **options| counter.increment(*args, **options) }
    end

    it "counts every attempt per IP and reopens 60 seconds after the first" do
      first = Time.current.change(usec: 0)
      emails = ["rate@example.test", "invalid", " RATE@example.test ", "second@example.test"] + ["invalid"] * 6

      emails.each_with_index do |email, index|
        travel_to(first + (index * 5).seconds) do
          submit(email)
          expect(response).not_to have_http_status(:too_many_requests)
        end
      end

      travel_to(first + 50.seconds) do
        before = identity_counts

        expect { submit("blocked@example.test") }.not_to change(BetaSignup, :count)

        expect(response).to have_http_status(:too_many_requests)
        expect(identity_counts).to eq(before)
        expect_beta_form(value: "blocked@example.test")
        assert_select "form [role=alert]", text: "Too many attempts. Please try again later."

        expect { submit("other-ip@example.test", ip: "192.0.2.2") }.to change(BetaSignup, :count).by(1)
        expect(response).to have_http_status(:see_other)
      end

      travel_to(first + 59.seconds) do
        expect { submit("still-blocked@example.test") }.not_to change(BetaSignup, :count)
        expect(response).to have_http_status(:too_many_requests)
      end

      travel_to(first + 60.seconds) do
        expect { submit("after@example.test") }.to change(BetaSignup, :count).by(1)
        expect(response).to have_http_status(:see_other)
      end
    end
  end

  describe "GET /beta_signups/:token/survey" do
    it "shows only the thank-you placeholder and writes nothing on refresh" do
      submit("survey@example.test")
      signup = BetaSignup.find_by!(email: "survey@example.test")
      saved = signup.attributes

      2.times do
        before = identity_counts

        expect { get survey_path_for(signup) }.not_to change(BetaSignup, :count)

        expect(response).to have_http_status(:ok)
        main = Nokogiri::HTML5(response.body).at_css("main")
        expect(main.text.squish).to eq("Thanks — you are on the list.")
        expect(main.css("form, input")).to be_empty
        expect(response.body).not_to include(signup.email)
        expect(identity_counts).to eq(before)
        expect(signup.reload.attributes).to eq(saved)
      end

      # A placeholder locator, not a login link: it does not expire.
      travel 1.year do
        get survey_path_for(signup)
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Thanks — you are on the list.")
      end
    end

    it "returns 404 for an unknown token and for the numeric row id" do
      signup = BetaSignup.capture("lookup@example.test")

      [SecureRandom.base58(24), signup.id.to_s].each do |locator|
        get "/beta_signups/#{locator}/survey"

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(signup.email)
      end
    end
  end

  describe "overlapping duplicate submissions" do
    # Committed rows on separate connections; only this example's row is removed.
    self.use_transactional_tests = false

    it "commits one row and sends both requests to the same survey URL" do
      email = "overlap-#{SecureRandom.hex(8)}@example.test"
      barrier = Concurrent::CyclicBarrier.new(2)
      threads = []

      begin
        before = BetaSignup.count
        [email, " #{email.upcase} "].each do |submitted|
          threads << Thread.new do
            Thread.current.report_on_exception = false
            ActiveRecord::Base.connection_pool.with_connection do
              client = ActionDispatch::Integration::Session.new(Rails.application)
              raise "Workers did not start together" unless barrier.wait(10)

              client.post beta_signups_path, params: { beta_signup: { email: submitted } }
              [client.response.status, URI.parse(client.response.location).path]
            end
          end
        end
        threads.each { |thread| raise "Overlapping submissions timed out" unless thread.join(15) }
        results = threads.map(&:value)

        signup = BetaSignup.find_by!(email: email)
        expect(BetaSignup.count).to eq(before + 1)
        expect(results).to all(eq([303, survey_path_for(signup)]))
      ensure
        threads.each do |thread|
          thread.kill if thread.alive?
          begin
            thread.join(5)
          rescue StandardError
            nil # The main join above already reported a worker failure.
          end
        end
        BetaSignup.where(email: email).find_each(&:destroy!)
      end
    end
  end
end
