# frozen_string_literal: true

require "rails_helper"

# Unit tests — verify prompt configuration without making API calls.
RSpec.describe AppDemo::AiPrompts::Summarizer do
  subject(:prompt) { described_class.new(text_to_summarize: "A long text about Ruby programming.") }

  describe "#system_prompt" do
    it "returns summarizer instructions" do
      expect(prompt.system_prompt).to include("concise summarizer")
    end
  end

  describe "#content" do
    it "includes the text to summarize" do
      expect(prompt.content).to include("A long text about Ruby programming.")
    end
  end

  describe "configuration" do
    it "uses ruby_llm provider" do
      expect(prompt.provider).to eq(:ruby_llm)
    end

    it "uses claude-haiku-4-5 model" do
      expect(prompt.model).to eq("claude-haiku-4-5")
    end

    it "uses temperature 0.3" do
      expect(prompt.temperature).to eq(0.3)
    end
  end

  # Integration test — uses VCR cassette for real API call.
  # Tagged :integration so validate_setup's smoke test excludes it. Also skips
  # when no LLM API key is configured. To re-record: delete the cassette file
  # and run with valid API keys.
  describe "integration", :vcr, :integration do
    it "summarizes text via Ai::Client.from_prompt" do
      anthropic = Rails.application.credentials.dig(:llm, :anthropic)
      skip "llm.anthropic not configured in test credentials" if anthropic.blank? || anthropic.to_s.start_with?("test-")
      VCR.use_cassette("app_demo/summarizer_integration") do
        prompt = described_class.new(
          text_to_summarize: "Ruby is an interpreted, high-level, general-purpose programming language. " \
            "It was designed with an emphasis on programming productivity and simplicity."
        )
        result = Ai::Client.from_prompt(prompt).ask(prompt.content)
        expect(result).to be_a(String)
        expect(result.length).to be > 10
      end
    end
  end
end
