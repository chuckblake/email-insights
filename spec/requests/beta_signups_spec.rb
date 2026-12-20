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
    it "shows the survey with confirmation and writes nothing on refresh" do
      submit("survey@example.test")
      signup = BetaSignup.find_by!(email: "survey@example.test")
      saved = signup.attributes

      2.times do
        before = identity_counts

        expect { get survey_path_for(signup) }.not_to change(BetaSignup, :count)

        expect(response).to have_http_status(:ok)
        main = Nokogiri::HTML5(response.body).at_css("main")
        expect(main.text.squish).to include("Thanks — you are on the list.")
        expect(main.at_css("form")["action"]).to eq(survey_path_for(signup))
        expect(response.body).not_to include(signup.email)
        expect(identity_counts).to eq(before)
        expect(signup.reload.attributes).to eq(saved)
      end

      # A survey locator, not a login link: it does not expire.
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
        expect(response.body).to be_empty
        expect(response.body).not_to include(signup.email)
      end
    end
  end

  let(:lead) { BetaSignup.capture("private@example.test") }
  let(:survey_url) { survey_path_for(lead) }
  let(:conversation_url) { "/beta_signups/#{lead.token}/conversation" }
  let(:answers) do
    { role_key: "agency", frustration: "Personal detail", workaround_keys: %w[manual ai],
      monthly_time_key: "hours_1_3", product_key: "competitive_intelligence" }
  end

  def main_content
    Nokogiri::HTML5(response.body).at_css("main")
  end

  def submit_step(path, values)
    post path, params: { beta_signup: values }
  end

  describe "GET beta survey form" do
    it "presents the five questions, catalog and specify inputs in order" do
      get survey_url
      main = main_content
      expect(main.at_css("h1").text).to eq("Help shape Email Insights")
      expect(main.text.squish).to include("Tell us how you research potential clients or improve your own email program. This takes about a minute.")
      expect(main.css("legend, label[for=beta_signup_frustration]").map(&:text)).to eq([
        "Which best describes you?",
        "In the last 30 days, what made winning a client or improving an email campaign difficult?",
        "How do you currently handle that problem?",
        "Roughly how much time does your team spend dealing with this problem each month?",
        "If Email Insights could do just ONE of these things for you, which would be most valuable?"
      ])
      expect(main.at_css("textarea")["name"]).to eq("beta_signup[frustration]")
      expect(main.text).to include("Tell us what happened and why it mattered.")
      expect(main.css("input[type=text]").map { |i| i["name"] }).to eq(%w[beta_signup[role_other] beta_signup[workaround_other] beta_signup[product_other]])
      expect(main.css("fieldset label[for]").map(&:text)).to eq(["Please specify."] * 3)
      expect(main.css("input[type=checkbox][required]")).to be_empty
      expect(main.at_css("input[type=submit]")["value"]).to eq("Join the beta →")

      BetaSignup.survey_options.each do |field, choices|
        multi = field == :workaround_keys
        name = "beta_signup[#{field}]#{"[]" if multi}"
        inputs = main.css("input[name='#{name}']")
        expect(inputs.map { |i| i["type"] }.uniq).to eq([multi ? "checkbox" : "radio"])
        keys = inputs.map { |i| i["value"] }
        expect(keys).to match_array(choices.keys)
        expect(keys).to eq(choices.keys) unless field == :product_key
        inputs.each { |i| expect(i.ancestors("label").first.text.squish).to eq(choices.fetch(i["value"])) }
      end
    end

    it "reshuffles only the substantive products, including on validation failure" do
      canonical = BetaSignup.survey_options[:product_key].keys
      original_seed = srand(18)
      orders = [18, 32, 98].map do |seed|
        srand(seed)
        seed == 18 ? get(survey_url) : submit_step(survey_url, { role_key: "" })
        values = main_content.css("input[name='beta_signup[product_key]']").map { |i| i["value"] }
        expect(values[0...-2]).to match_array(canonical - %w[none other])
        expect(values.last(2)).to eq(%w[none other])
        values
      end
      expect(orders.uniq.length).to be > 1
      expect(BetaSignup.survey_options[:product_key].keys).to eq(canonical)
    ensure
      srand(original_seed)
    end
  end

  describe "POST /beta_signups/:token/survey" do
    it "keeps agency prospecting interest on the original early access record" do
      submit_step(survey_url, answers.merge(role_key: "agency", product_key: "prospecting"))

      expect(response).to have_http_status(:see_other)
      expect(lead.reload.product_key).to eq("prospecting")
    end

    it "saves the answers only and resumes the unanswered follow-up without disclosing them" do
      original = lead.attributes.slice("email", "token", "created_at")
      counts = [BetaSignup.count, *identity_counts]
      assert_no_enqueued_jobs do
        submit_step(survey_url, answers.merge(email: "new@example.test", id: 123, token: "wrong",
          created_at: 1.year.ago, survey_completed_at: 1.year.ago, conversation_opt_in: "1"))
        expect(response).to have_http_status(:see_other)
        expect(response).to redirect_to(survey_url)
        expect(request.filtered_parameters["beta_signup"]).to eq("[FILTERED]")
        expect(lead.reload).to have_attributes(answers)
        expect(lead.survey_completed_at).to be_within(5.seconds).of(Time.current)
        expect(lead.attributes.slice(*original.keys)).to eq(original)
        expect(lead.conversation_opt_in).to be_nil
        submit_step(survey_url, { role_key: "other" })
        expect(response).to have_http_status(:see_other)
        expect(lead.reload).to have_attributes(answers)
        2.times do
          get survey_url
          main = main_content
          expect(main.text).to include("Thanks — you are on the list.", "Interested in helping us build Email Insights?",
            "We're inviting a small group of marketers to work directly with us on the first version.",
            "I'd be happy to participate in a 20-minute conversation.")
          expect(main.text).not_to include(lead.email)
          expect(main.text).not_to include(answers[:frustration])
          expect(main.at_css("input[type=checkbox]")["name"]).to eq("beta_signup[conversation_opt_in]")
          expect(main.at_css("input[type=submit]")["value"]).to eq("Save")
          expect(main.css("textarea, input[type=radio]")).to be_empty
        end
      end
      expect([BetaSignup.count, *identity_counts]).to eq(counts)
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "associates errors, escapes reflected text and retains choices and unused explanations" do
      saved = lead.attributes
      text = "<script>alert(1)</script>"
      submit_step(survey_url, answers.merge(frustration: text, role_other: text, product_key: "other", product_other: " "))
      expect(response).to have_http_status(:unprocessable_content)
      main = main_content
      expect(main.css("script")).to be_empty
      expect(main.at_css("textarea").text).to eq(text)
      expect(main.at_css("#beta_signup_role_other")["value"]).to eq(text)
      expect(main.css("input[checked]").map { |i| i["value"] }).to match_array(%w[agency manual ai hours_1_3 other])
      id = main.at_css("#beta_signup_product_other")["aria-describedby"]
      expect(main.at_css("##{id}").text).to eq("Please specify.")
      expect(lead.reload.attributes).to eq(saved)
    end

    it "handles missing, malformed and invalid fields without a write" do
      [nil, "bad", { role_key: ["agency"], workaround_keys: "paid_tool" }].each do |input|
        submit_step(survey_url, input)
        expect(response).to have_http_status(:unprocessable_content)
        expect(main_content.at_css("#role_key-error").text).to eq(input.is_a?(Hash) ? "Select a valid answer." : "Select an answer.")
        expect(lead.reload.survey_completed_at).to be_nil
      end
    end
  end

  describe "POST /beta_signups/:token/conversation" do
    it "redirects early attempts and rejects invalid choices after survey completion" do
      submit_step(conversation_url, { conversation_opt_in: "1" })
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(survey_url)
      expect(lead.reload.conversation_opt_in).to be_nil
      lead.submit_survey(answers)
      submit_step(conversation_url, { conversation_opt_in: "yes" })
      expect(response).to have_http_status(:unprocessable_content)
      main = main_content
      id = main.at_css("input[type=checkbox]")["aria-describedby"]
      expect(main.at_css("##{id}").text).to eq("Select a valid answer.")
      expect(lead.reload.conversation_opt_in).to be_nil
    end

    { "1" => true, "0" => false, nil => false }.each do |choice, expected|
      it "records #{choice.inspect} once and returns just the confirmation" do
        lead.submit_survey(answers)
        counts = [BetaSignup.count, *identity_counts]
        input = { frustration: "override", email: "spoof@example.test" }
        input[:conversation_opt_in] = choice if choice
        assert_no_enqueued_jobs do
          submit_step(conversation_url, input)
          expect(response).to have_http_status(:see_other)
          expect(response).to redirect_to(survey_url)
          expect(lead.reload.conversation_opt_in).to eq(expected)
          expect(lead.email).to eq("private@example.test")
          expect(lead.frustration).to eq(answers[:frustration])
          saved = lead.attributes
          submit_step(conversation_url, { conversation_opt_in: expected ? "0" : "1" })
          expect(response).to have_http_status(:see_other)
          submit_step(survey_url, answers.merge(role_key: "other"))
          expect(response).to have_http_status(:see_other)
          expect(lead.reload.attributes).to eq(saved)
          follow_redirect!
          expect(main_content.text.squish).to eq("Thanks — you are on the list.")
          expect(main_content.css("form, input")).to be_empty
        end
        expect([BetaSignup.count, *identity_counts]).to eq(counts)
        expect(ActionMailer::Base.deliveries).to be_empty
      end
    end
  end

  describe "survey request protection" do
    it "returns empty 404s on both writes for unknown tokens and numeric ids" do
      [SecureRandom.base58(24), lead.id].each do |locator|
        %w[survey conversation].each do |step|
          submit_step("/beta_signups/#{locator}/#{step}", answers)
          expect(response).to have_http_status(:not_found)
          expect(response.body).to be_empty
        end
      end
    end

    it "rejects cross-site submissions on both writes with forgery protection enabled" do
      original = ActionController::Base.allow_forgery_protection
      ActionController::Base.allow_forgery_protection = true
      cross_site = { "Sec-Fetch-Site" => "cross-site" }
      same_origin = { "Sec-Fetch-Site" => "same-origin" }

      post survey_url, params: { beta_signup: answers }, headers: cross_site
      expect(response).to have_http_status(:unprocessable_content)
      expect(lead.reload.survey_completed_at).to be_nil
      post survey_url, params: { beta_signup: answers }, headers: same_origin
      expect(response).to have_http_status(:see_other)

      input = { beta_signup: { conversation_opt_in: "1" } }
      post conversation_url, params: input, headers: cross_site
      expect(response).to have_http_status(:unprocessable_content)
      expect(lead.reload.conversation_opt_in).to be_nil
      post conversation_url, params: input, headers: same_origin
      expect(response).to have_http_status(:see_other)
      expect(lead.reload.conversation_opt_in).to be(true)
    ensure
      ActionController::Base.allow_forgery_protection = original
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
