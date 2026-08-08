# frozen_string_literal: true

require "rails_helper"

# Integration tests that make real API calls (recorded by VCR).
# To re-record cassettes, delete spec/cassettes/ai_integration/ and run specs
# with valid API keys in test credentials.
#
# Tagged :integration so validate_setup's smoke test excludes them. Each test
# also skips when the relevant API key is missing or placeholder, so running
# the full suite without keys stays green.
RSpec.describe "AI integration", :vcr, :integration do
  def skip_without_key(key_path)
    value = Rails.application.credentials.dig(*key_path)
    skip "#{key_path.join('.')} not configured in test credentials" if value.blank? || value.to_s.start_with?("test-")
  end

  describe "Ai::Client.ask (RubyLLM)" do
    it "gets a response from the default model" do
      skip_without_key([:llm, :anthropic])
      VCR.use_cassette("ai_integration/rubyllm_ask") do
        result = Ai::Client.ask("Reply with only the word 'pong'.")
        expect(result).to be_a(String)
        expect(result.downcase).to include("pong")
      end
    end
  end

  describe "Ai::Client.from_rubyllm" do
    it "gets a response with a specified model" do
      skip_without_key([:llm, :anthropic])
      VCR.use_cassette("ai_integration/rubyllm_from_rubyllm") do
        client = Ai::Client.from_rubyllm(
          model: "claude-haiku-4-5",
          system_prompt: "You are a helpful assistant. Be extremely concise."
        )
        result = client.ask("What is 2 + 2? Reply with just the number.")
        expect(result).to be_a(String)
        expect(result).to include("4")
      end
    end
  end

  describe "Ai::Client.from_anthropic" do
    it "gets a response from the Anthropic API directly" do
      skip_without_key([:llm, :anthropic])
      VCR.use_cassette("ai_integration/anthropic_ask") do
        client = Ai::Client.from_anthropic(
          model: "claude-haiku-4-5",
          system_prompt: "Reply with only the word requested."
        )
        result = client.ask("Say 'hello'.")
        expect(result).to be_a(String)
        expect(result.downcase).to include("hello")
      end
    end
  end

  describe "Ai::Client.from_openai" do
    it "gets a response from the OpenAI API directly" do
      skip_without_key([:llm, :openai])
      VCR.use_cassette("ai_integration/openai_ask") do
        client = Ai::Client.from_openai(
          model: "gpt-4o-mini",
          system_prompt: "Reply with only the word requested."
        )
        result = client.ask("Say 'world'.")
        expect(result).to be_a(String)
        expect(result.downcase).to include("world")
      end
    end
  end

  describe "Ai::ResponseParser with real responses" do
    it "parses a JSON response from the LLM" do
      skip_without_key([:llm, :anthropic])
      VCR.use_cassette("ai_integration/rubyllm_json_response") do
        result = Ai::Client.ask(
          'Return valid JSON: {"color": "blue", "count": 3}. Only output the JSON, nothing else.'
        )
        parsed = Ai::ResponseParser.new.parse(result)
        expect(parsed).to be_a(Hash)
        expect(parsed[:color] || parsed["color"]).to eq("blue")
      end
    end
  end
end
