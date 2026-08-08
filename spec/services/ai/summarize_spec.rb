# frozen_string_literal: true

require "rails_helper"

# Unit tests mock at the Ai::Client level (per docs/conventions/integrations/ai.md).
# The :integration block below makes a real API call recorded by VCR, matching
# spec/services/ai/integration_spec.rb. The structural quality eval for this
# capability lives in spec/evals/summarize_eval_spec.rb.
RSpec.describe Ai::Summarize do
  fixtures :accounts, :users

  describe ".call" do
    let(:client) { instance_double(Ai::Clients::RubyLLM) }

    before do
      allow(client).to receive(:ask).and_return("  A concise summary.  ")
      allow(Ai::Client).to receive(:from_rubyllm).and_return(client)
    end

    it "returns a success result with the stripped summary" do
      result = described_class.call(text: "Some long text about Ruby.")

      expect(result).to be_success
      expect(result).not_to be_failure
      expect(result.summary).to eq("A concise summary.")
      expect(result.error).to be_nil
    end

    it "renders the repo prompt with the text and word bound" do
      allow(Ai::Prompt).to receive(:render).and_call_original

      described_class.call(text: "Some text", max_words: 50)

      expect(Ai::Prompt).to have_received(:render)
        .with("ai/summarize", text: "Some text", max_words: 50)
    end

    it "dispatches with the summarize purpose and account/user attribution for the AiCall ledger" do
      account = accounts(:default_account)
      user = users(:regular_user)

      described_class.call(text: "Some text", account: account, user: user)

      expect(Ai::Client).to have_received(:from_rubyllm).with(
        hash_including(
          model: Ai::Summarize::MODEL,
          purpose: "summarize",
          account: account,
          user: user
        )
      )
    end

    it "returns a failure result when the client raises an AI error" do
      allow(client).to receive(:ask).and_raise(Ai::TimeoutError.new("timed out"))

      result = described_class.call(text: "Some text")

      expect(result).to be_failure
      expect(result.summary).to be_nil
      expect(result.error).to be_a(Ai::TimeoutError)
    end

    it "surfaces budget exhaustion as a failure result" do
      allow(client).to receive(:ask).and_raise(Ai::BudgetExceededError.new("over budget"))

      result = described_class.call(text: "Some text", account: accounts(:default_account))

      expect(result).to be_failure
      expect(result.error).to be_a(Ai::BudgetExceededError)
    end

    it "returns a failure result for blank text without dispatching" do
      result = described_class.call(text: "")

      expect(result).to be_failure
      expect(result.error).to be_a(Ai::InvalidRequestError)
      expect(Ai::Client).not_to have_received(:from_rubyllm)
    end
  end

  describe "integration", :vcr, :integration do
    def skip_without_key(key_path)
      value = Rails.application.credentials.dig(*key_path)
      skip "#{key_path.join('.')} not configured in test credentials" if value.blank? || value.to_s.start_with?("test-")
    end

    it "summarizes real text via the API" do
      skip_without_key([:llm, :anthropic])
      VCR.use_cassette("ai_summarize/basic") do
        result = described_class.call(max_words: 40, text: <<~TEXT)
          The engineering team migrated the primary database to PostgreSQL 16
          on Tuesday. The upgrade required 40 minutes of read-only mode, after
          which nightly backups were re-enabled and replication lag returned
          to normal within the hour.
        TEXT

        expect(result).to be_success
        expect(result.summary).to be_present
        expect(result.summary.downcase).to include("postgres")
      end
    end
  end
end
