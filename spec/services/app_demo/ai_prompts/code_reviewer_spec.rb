# frozen_string_literal: true

require "rails_helper"

# Unit tests — verify prompt configuration without making API calls.
RSpec.describe AppDemo::AiPrompts::CodeReviewer do
  subject(:prompt) { described_class.new(code: "def hello; puts 'hi'; end") }

  describe "#system_prompt" do
    it "returns code review instructions" do
      expect(prompt.system_prompt).to include("code reviewer")
    end
  end

  describe "#content" do
    it "includes the code to review" do
      expect(prompt.content).to include("def hello; puts 'hi'; end")
    end
  end

  describe "configuration" do
    it "uses ruby_llm provider" do
      expect(prompt.provider).to eq(:ruby_llm)
    end

    it "uses claude-haiku-4-5 model" do
      expect(prompt.model).to eq("claude-haiku-4-5")
    end

    it "uses temperature 0.2" do
      expect(prompt.temperature).to eq(0.2)
    end
  end

  # Integration test — uses VCR cassette for real API call.
  # Tagged :integration so validate_setup's smoke test excludes it. Also skips
  # when no LLM API key is configured. To re-record: delete the cassette file
  # and run with valid API keys.
  describe "integration", :vcr, :integration do
    it "reviews code via Ai::Client.from_prompt" do
      anthropic = Rails.application.credentials.dig(:llm, :anthropic)
      skip "llm.anthropic not configured in test credentials" if anthropic.blank? || anthropic.to_s.start_with?("test-")
      VCR.use_cassette("app_demo/code_reviewer_integration") do
        prompt = described_class.new(code: "def hello; puts 'hi'; end")
        result = Ai::Client.from_prompt(prompt).ask(prompt.content)
        expect(result).to be_a(String)
        expect(result.length).to be > 10
      end
    end
  end
end
