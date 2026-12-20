# frozen_string_literal: true

require "rails_helper"

RSpec.describe BetaSignup do
  # 64 + 1 + 63 + 1 + 63 + 1 + 61 = 254 characters; labels stay within DNS limits.
  let(:longest_email) { "#{"a" * 64}@#{"b" * 63}.#{"c" * 63}.#{"d" * 61}" }

  describe "email normalization" do
    it "strips and downcases before saving" do
      signup = described_class.capture(" Person@Example.test ")

      expect(signup).to be_persisted
      expect(signup.reload.email).to eq("person@example.test")
    end
  end

  describe "email validation" do
    {
      "blank" => "",
      "whitespace only" => "   ",
      "missing" => nil,
      "malformed" => "not-an-email",
      "255 characters" => "#{"a" * 64}@#{"b" * 63}.#{"c" * 63}.#{"d" * 62}"
    }.each do |description, email|
      it "rejects a #{description} email with one message and saves nothing" do
        signup = nil

        expect { signup = described_class.capture(email) }.not_to change(described_class, :count)

        expect(signup).not_to be_persisted
        expect(signup.errors[:email]).to eq(["Enter a valid work email."])
        expect(signup.errors.attribute_names).to eq([:email])
      end
    end

    it "never truncates an overlong email" do
      email = "#{longest_email}x"

      signup = described_class.capture(email)

      expect(signup.email).to eq(email)
      expect(signup.email.length).to eq(255)
    end

    it "accepts the 254-character boundary unchanged" do
      expect(longest_email.length).to eq(254)

      signup = described_class.capture(longest_email)

      expect(signup).to be_persisted
      expect(signup.reload.email).to eq(longest_email)
    end

    it "accepts personal domains" do
      expect(described_class.capture("someone@gmail.com")).to be_persisted
    end
  end

  describe ".capture" do
    it "issues a random 24-character token per row" do
      first = described_class.capture("first@example.test")
      second = described_class.capture("second@example.test")

      expect(first.token).to match(/\A[[:alnum:]]{24}\z/)
      expect(second.token).to match(/\A[[:alnum:]]{24}\z/)
      expect(first.token).not_to eq(second.token)
    end

    it "returns the saved row unchanged for a normalized duplicate" do
      original = described_class.capture("person@example.test")
      saved = original.reload.attributes

      travel 5.seconds do
        duplicate = nil

        expect { duplicate = described_class.capture(" PERSON@Example.TEST ") }
          .not_to change(described_class, :count)

        expect(duplicate).to be_persisted
        expect(duplicate.id).to eq(original.id)
        expect(duplicate.token).to eq(original.token)
        expect(original.reload.attributes).to eq(saved)
      end
    end
  end

  describe "database constraints" do
    it "rejects a second row with the same email even without the model" do
      described_class.capture("unique@example.test")

      expect {
        described_class.insert_all!([{ email: "unique@example.test", token: SecureRandom.base58(24) }])
      }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "rejects a reused token" do
      existing = described_class.capture("token-owner@example.test")

      expect {
        described_class.insert_all!([{ email: "other-owner@example.test", token: existing.token }])
      }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  let(:signup) { described_class.capture("survey@example.test") }
  let(:answers) do
    { role_key: "agency", workaround_keys: %w[manual ai], monthly_time_key: "hours_1_3", product_key: "email_monitoring" }
  end

  describe ".survey_options" do
    it "keeps the published catalog in order with stable keys" do
      catalogs = described_class.survey_options
      expect(catalogs.keys).to eq(%i[role_key workaround_keys monthly_time_key product_key])
      expect(catalogs.transform_values(&:keys)).to eq(
        role_key: %w[single_company team_lead agency freelance founder technical other],
        workaround_keys: %w[manual platform paid_tool ai colleague reactive no_solution other],
        monthly_time_key: %w[under_1 hours_1_3 hours_4_8 hours_9_20 over_20 not_addressed unsure],
        product_key: %w[prospecting competitive_intelligence journey_research email_monitoring quality_assurance recommendations benchmarking none other]
      )
      expect(catalogs[:monthly_time_key]["hours_1_3"]).to eq("1–3 hours")
      expect(catalogs[:product_key]["other"]).to eq("Something else — please specify.")
    end
  end

  describe "#submit_survey" do
    it "saves only the answers, normalizes checkboxes and preserves identity on duplicate capture" do
      original = signup.attributes.slice("email", "token", "created_at")
      input = answers.merge(workaround_keys: ["", "manual", "ai", "  ", "manual"], frustration: "  I missed a send.\n",
        email: "wrong@example.test", token: "wrong", created_at: 1.day.ago, conversation_opt_in: true,
        survey_completed_at: 1.year.ago, role_other: "ignore", workaround_other: "ignore", product_other: "ignore")
      freeze_time do
        expect(signup.submit_survey(input.stringify_keys)).to be(true)
        expect(signup.reload.survey_completed_at).to eq(Time.current)
      end
      expect(signup.attributes.slice(*original.keys)).to eq(original)
      expect(signup).to have_attributes(**answers, frustration: input[:frustration], conversation_opt_in: nil,
        role_other: nil, workaround_other: nil, product_other: nil)
      expect(described_class.capture(" SURVEY@example.test ").attributes).to eq(signup.attributes)
    end

    it "permits blank frustration and text at the exact limits" do
      text = "á" * 200
      input = answers.merge(role_key: "other", workaround_keys: %w[other], product_key: "other",
        role_other: text, product_other: text, workaround_other: text, frustration: " " * 2_000)
      expect(signup.submit_survey(input)).to be(true)
      expect(signup.reload).to have_attributes(input)
    end

    it "reports missing questions and allows retry on the same object" do
      expect(signup.submit_survey(workaround_keys: [" ", ""])).to be(false)
      described_class.survey_options.each_key { |key| expect(signup.errors[key]).to eq(["Select an answer."]) }
      expect(signup.submit_survey(answers)).to be(true)
      expect(signup.reload.frustration).to be_nil
    end

    it "rejects unknown values and malformed shapes without storing any answers" do
      original = signup.attributes
      { role_key: ["fake", ["agency"], 3], monthly_time_key: ["other", false], product_key: ["bogus", {}],
        workaround_keys: ["manual", ["manual", 1], %w[bogus]], frustration: [1], role_other: [[]] }.each do |key, values|
        values.each do |value|
          expect(signup.submit_survey(answers.merge(key => value))).to be(false)
          expect(signup.errors[key]).to eq(["Select a valid answer."])
          expect(signup.reload.attributes).to eq(original)
        end
      end
    end

    it "checks all selected explanations, keeps text for corrections and enforces both limits" do
      input = answers.merge(role_key: "other", workaround_keys: %w[other], product_key: "other", product_other: "   ")
      expect(signup.submit_survey(input)).to be(false)
      fields = %i[role_other workaround_other product_other]
      fields.each { |field| expect(signup.errors[field]).to eq(["Please specify."]) }

      input.merge!(fields.index_with { "x" * 201 }).merge!(frustration: "x" * 2_001)
      expect(signup.submit_survey(input)).to be(false)
      fields.each { |field| expect(signup.errors[field]).to eq(["Use at most 200 characters."]) }
      expect(signup.errors[:frustration]).to eq(["Use at most 2,000 characters."])
      expect(signup).to have_attributes(input)
      expect(signup.reload.survey_completed_at).to be_nil
    end

    it "rolls back a storage error and accepts a retry" do
      original = signup.attributes
      allow(signup).to receive(:save!).and_wrap_original do |method, *args|
        method.call(*args)
        raise ActiveRecord::StatementInvalid, "failed write"
      end
      expect { signup.submit_survey(answers) }.to raise_error(ActiveRecord::StatementInvalid)
      expect(signup.reload.attributes).to eq(original)
      allow(signup).to receive(:save!).and_call_original
      expect(signup.submit_survey(answers)).to be(true)
    end
  end

  describe "#save_conversation" do
    it "requires a completed survey and distinguishes unanswered from false" do
      expect(signup.save_conversation(true)).to be(false)
      expect(signup.errors[:base]).to eq(["Complete the survey first."])
      signup.submit_survey(answers)
      [nil, 1, "1", "false"].each do |invalid|
        expect(signup.save_conversation(invalid)).to be(false)
        expect(signup.errors[:conversation_opt_in]).to eq(["Select a valid answer."])
        expect(signup.reload.conversation_opt_in).to be_nil
      end
      expect(signup.save_conversation(false)).to be(true)
      expect(signup.reload.conversation_opt_in).to be(false)
    end

    it "keeps the first answers, timestamps and choice across stale instances" do
      stale = described_class.find(signup.id)
      signup.submit_survey(answers)
      signup.save_conversation(true)
      original = signup.reload.attributes
      travel 1.day do
        expect(stale.submit_survey({})).to be(true)
        expect(stale.save_conversation(false)).to be(true)
      end
      expect(signup.reload.attributes).to eq(original)
    end
  end

  describe "overlapping submissions" do
    self.use_transactional_tests = false

    it "commits one complete set of answers and keeps the first follow-up" do
      lead = described_class.capture("#{SecureRandom.hex(8)}@example.test")
      ready = Queue.new
      start = Queue.new
      inputs = [answers, answers.merge(role_key: "founder", product_key: "none")]
      workers = inputs.map do |input|
        Thread.new do
          described_class.connection_pool.with_connection do
            stale = described_class.find(lead.id)
            ready << true
            start.pop
            raise "invalid survey" unless stale.submit_survey(input)
            raise "invalid choice" unless stale.save_conversation(input == inputs.first)

            stale.reload.attributes
          end
        end
      end
      Timeout.timeout(15) do
        workers.size.times { ready.pop }
        workers.size.times { start << true }
        results = workers.map(&:value)
        expect(results).to all(eq(lead.reload.attributes))
        expect(inputs).to include(lead.attributes.symbolize_keys.slice(*answers.keys))
        expect(lead.conversation_opt_in).not_to be_nil
      end
    ensure
      workers&.each { |thread| thread.kill.join if thread.alive? }
      lead&.destroy!
    end
  end
end
