# frozen_string_literal: true

require "rails_helper"

# Unit tests — mocks are appropriate here to test client behavior in isolation.
# For real API call tests, see spec/services/ai/integration_spec.rb (uses VCR cassettes).
RSpec.describe Ai::Clients::RubyLLM do
  let(:prompt_class) do
    Class.new do
      include Ai::Promptable
      def system_prompt = "You are helpful."
      def model = "claude-haiku-4-5"
    end
  end

  let(:prompt) { prompt_class.new }
  let(:client) { described_class.new(prompt) }

  let(:mock_chat) { instance_double(RubyLLM::Chat) }
  # Tokens are stubbed because the adapter extracts usage
  # for the AiCall ledger (Ai::Instrumentation) from the returned message.
  let(:mock_message) { instance_double(RubyLLM::Message, content: "Hello!", blank?: false, tokens: RubyLLM::Tokens.new(input: 10, output: 20)) }

  before do
    allow(RubyLLM).to receive(:chat).and_return(mock_chat)
    allow(mock_chat).to receive(:with_temperature).and_return(mock_chat)
    allow(mock_chat).to receive(:with_instructions).and_return(mock_chat)
    allow(mock_chat).to receive(:with_tools).and_return(mock_chat)
    allow(mock_chat).to receive(:with_schema).and_return(mock_chat)
    allow(mock_chat).to receive(:ask).and_return(mock_message)
  end

  describe "#ask" do
    it "sends text and returns response string" do
      result = client.ask("Hello")
      expect(result).to eq("Hello!")
    end

    it "applies system prompt" do
      client.ask("Hello")
      expect(mock_chat).to have_received(:with_instructions).with("You are helpful.")
    end

    it "applies temperature when present" do
      prompt_with_temp = Class.new do
        include Ai::Promptable
        def system_prompt = "Hi"
        def temperature = 0.5
      end.new

      described_class.new(prompt_with_temp).ask("Hello")
      expect(mock_chat).to have_received(:with_temperature).with(0.5)
    end

    it "raises Ai::InvalidRequestError when content is nil" do
      no_content_class = Class.new do
        include Ai::Promptable
        def system_prompt = "Hi"
        def model = "claude-haiku-4-5"
        def content = nil
      end
      nil_client = described_class.new(no_content_class.new)
      expect { nil_client.ask }.to raise_error(Ai::InvalidRequestError, /content is required/)
    end

    it "passes file attachment with: option" do
      allow(mock_chat).to receive(:ask).with("Analyze", with: "/path/to/file.pdf").and_return(mock_message)
      result = client.ask("Analyze", with: "/path/to/file.pdf")
      expect(result).to eq("Hello!")
    end

    it "passes schema to chat when provided" do
      client.ask("Hello", schema: { type: "object" })
      expect(mock_chat).to have_received(:with_schema).with({ type: "object" })
    end

    it "marks the source for Anthropic caching and sends the question once" do
      allow(mock_chat).to receive(:model).and_return(Struct.new(:provider).new("anthropic"))
      expect(mock_chat).to receive(:add_message) do |message|
        expect(message.content).to eq("cached content")
        expect(message).to be_cache_until_here
      end
      expect(mock_chat).to receive(:ask).with("question").once.and_return(mock_message)
      client.ask(Ai::Client.cached_content("cached content", prompt: "question"))
    end
  end

  describe "error mapping" do
    let(:mock_response) { double("response", body: "error body") }

    it "maps RubyLLM::RateLimitError to Ai::RateLimitError" do
      allow(mock_chat).to receive(:ask).and_raise(RubyLLM::RateLimitError.new("rate limited", response: mock_response))
      expect { client.ask("Hello") }.to raise_error(Ai::RateLimitError)
    end

    it "maps RubyLLM::UnauthorizedError to Ai::AuthenticationError" do
      allow(mock_chat).to receive(:ask).and_raise(RubyLLM::UnauthorizedError.new("bad key", response: mock_response))
      expect { client.ask("Hello") }.to raise_error(Ai::AuthenticationError)
    end

    it "maps RubyLLM::BadRequestError to Ai::InvalidRequestError" do
      allow(mock_chat).to receive(:ask).and_raise(RubyLLM::BadRequestError.new("bad request", response: mock_response))
      expect { client.ask("Hello") }.to raise_error(Ai::InvalidRequestError)
    end

    it "maps Timeout::Error to Ai::TimeoutError" do
      allow(mock_chat).to receive(:ask).and_raise(::Timeout::Error.new("timeout"))
      expect { client.ask("Hello") }.to raise_error(Ai::TimeoutError)
    end

    it "preserves original_error" do
      original = RubyLLM::RateLimitError.new("rate limited", response: mock_response)
      allow(mock_chat).to receive(:ask).and_raise(original)

      expect { client.ask("Hello") }.to raise_error(Ai::RateLimitError) do |e|
        expect(e.original_error).to eq(original)
      end
    end

    it "does not double-wrap Ai::Error subclasses" do
      allow(mock_chat).to receive(:ask).and_raise(Ai::InvalidRequestError, "already wrapped")
      expect { client.ask("Hello") }.to raise_error(Ai::InvalidRequestError, "already wrapped")
    end
  end
end
