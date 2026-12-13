# frozen_string_literal: true

require "rails_helper"

# Unit tests — mocks are appropriate here to test routing and configuration.
# For real API call tests, see spec/services/ai/integration_spec.rb (uses VCR cassettes).
RSpec.describe Ai::Client do
  before do
    allow(Rails.application.credentials).to receive(:dig).and_return("sk-test")
  end

  def promptable_class(**overrides)
    Class.new do
      include Ai::Promptable

      overrides.each do |key, value|
        define_method(key) { value }
      end
    end
  end

  describe ".from_prompt" do
    it "routes :ruby_llm to Ai::Clients::RubyLLM" do
      prompt = promptable_class(system_prompt: "Hi", provider: :ruby_llm).new
      expect(described_class.from_prompt(prompt)).to be_a(Ai::Clients::RubyLLM)
    end

    it "routes :anthropic to Ai::Clients::Anthropic" do
      prompt = promptable_class(system_prompt: "Hi", provider: :anthropic).new
      expect(described_class.from_prompt(prompt)).to be_a(Ai::Clients::Anthropic)
    end

    it "routes :openai to Ai::Clients::OpenAI" do
      prompt = promptable_class(system_prompt: "Hi", provider: :openai).new
      expect(described_class.from_prompt(prompt)).to be_a(Ai::Clients::OpenAI)
    end

    it "raises Ai::InvalidRequestError for unknown provider" do
      prompt = promptable_class(system_prompt: "Hi", provider: :unknown).new
      expect { described_class.from_prompt(prompt) }.to raise_error(Ai::InvalidRequestError, /Unknown provider/)
    end
  end

  describe ".from_rubyllm" do
    it "returns Ai::Clients::RubyLLM" do
      client = described_class.from_rubyllm(model: "claude-haiku-4-5")
      expect(client).to be_a(Ai::Clients::RubyLLM)
    end

    it "passes model through" do
      client = described_class.from_rubyllm(model: "claude-sonnet-4")
      expect(client.prompt.model).to eq("claude-sonnet-4")
    end
  end

  describe ".from_anthropic" do
    it "returns Ai::Clients::Anthropic" do
      client = described_class.from_anthropic
      expect(client).to be_a(Ai::Clients::Anthropic)
    end

    it "defaults model to claude-sonnet-4" do
      client = described_class.from_anthropic
      expect(client.prompt.model).to eq("claude-sonnet-4")
    end
  end

  describe ".from_openai" do
    it "returns Ai::Clients::OpenAI" do
      client = described_class.from_openai
      expect(client).to be_a(Ai::Clients::OpenAI)
    end

    it "defaults model to gpt-4o" do
      client = described_class.from_openai
      expect(client.prompt.model).to eq("gpt-4o")
    end
  end

  describe ".ask" do
    it "delegates to RubyLLM client" do
      mock_chat = instance_double(RubyLLM::Chat)
      # tokens stubbed for the AiCall ledger extraction (Ai::Instrumentation)
      mock_message = instance_double(RubyLLM::Message, content: "Hello!", blank?: false, tokens: RubyLLM::Tokens.new(input: 10, output: 20))

      allow(RubyLLM).to receive(:chat).and_return(mock_chat)
      allow(mock_chat).to receive(:with_temperature).and_return(mock_chat)
      allow(mock_chat).to receive(:with_instructions).and_return(mock_chat)
      allow(mock_chat).to receive(:with_tools).and_return(mock_chat)
      allow(mock_chat).to receive(:ask).and_return(mock_message)

      result = described_class.ask("Hello")
      expect(result).to eq("Hello!")
    end
  end

  describe ".cached_content" do
    it "holds the text source and the question" do
      content = described_class.cached_content("large text", prompt: "Analyze this")

      expect(content).to be_a(Ai::Client::CachedContent)
      expect(content.source).to eq("large text")
      expect(content.prompt).to eq("Analyze this")
    end

    it "holds a PDF-typed URL attachment, preferring the url over text" do
      content = described_class.cached_content("ignored text", url: "https://example.com/doc.pdf", prompt: "Extract data")

      expect(content.source).to be_a(RubyLLM::Attachment)
      expect(content.source).to be_url
      expect(content.source.source.to_s).to eq("https://example.com/doc.pdf")
      expect(content.source.mime_type).to eq("application/pdf")
      expect(content.prompt).to eq("Extract data")
    end

    it "raises when neither text nor url provided" do
      expect { described_class.cached_content(prompt: "Analyze") }.to raise_error(Ai::InvalidRequestError, /requires text or url/)
    end

    [
      "https://exa mple.com/doc.pdf",
      "https:///doc.pdf",
      "/tmp/doc.pdf",
      "file:///tmp/doc.pdf",
      "ftp://example.com/doc.pdf"
    ].each do |bad_url|
      it "rejects #{bad_url.inspect} before building an attachment" do
        allow(RubyLLM::Attachment).to receive(:new).and_call_original

        expect { described_class.cached_content(url: bad_url, prompt: "Extract") }.to raise_error(Ai::InvalidRequestError, /url/)
        expect(RubyLLM::Attachment).not_to have_received(:new)
      end
    end
  end

  describe "InlinePrompt" do
    it "does not raise on system_prompt" do
      prompt = Ai::Client::InlinePrompt.new(
        provider: :ruby_llm,
        model: "claude-haiku-4-5",
        system_prompt_text: nil
      )
      expect(prompt.system_prompt).to be_nil
    end

    it "stores all config" do
      prompt = Ai::Client::InlinePrompt.new(
        provider: :anthropic,
        model: "claude-sonnet-4",
        temperature: 0.7,
        system_prompt_text: "Be concise",
        tools: [:tool_a]
      )
      expect(prompt.provider).to eq(:anthropic)
      expect(prompt.model).to eq("claude-sonnet-4")
      expect(prompt.temperature).to eq(0.7)
      expect(prompt.system_prompt).to eq("Be concise")
      expect(prompt.tools).to eq([:tool_a])
    end

    it "includes Ai::Promptable" do
      prompt = Ai::Client::InlinePrompt.new(provider: :ruby_llm, model: "claude-haiku-4-5")
      expect(prompt).to be_ephemeral
    end
  end
end
