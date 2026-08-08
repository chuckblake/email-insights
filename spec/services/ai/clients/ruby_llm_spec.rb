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
  # input_tokens/output_tokens are stubbed because the adapter extracts usage
  # for the AiCall ledger (Ai::Instrumentation) from the returned message.
  let(:mock_message) { instance_double(RubyLLM::Message, content: "Hello!", blank?: false, input_tokens: 10, output_tokens: 20) }

  before do
    allow(RubyLLM).to receive(:chat).and_return(mock_chat)
    allow(mock_chat).to receive(:with_temperature).and_return(mock_chat)
    allow(mock_chat).to receive(:with_instructions).and_return(mock_chat)
    allow(mock_chat).to receive(:with_tool).and_return(mock_chat)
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

    it "handles Content::Raw objects without raising on blank check" do
      raw_content = RubyLLM::Content::Raw.new([
        { type: "text", text: "cached content", cache_control: { type: "ephemeral" } },
        { type: "text", text: "prompt" }
      ])
      allow(mock_chat).to receive(:ask).with(raw_content).and_return(mock_message)
      result = client.ask(raw_content)
      expect(result).to eq("Hello!")
    end
  end

  describe "error mapping" do
    let(:mock_response) { double("response", body: "error body") }

    it "maps RubyLLM::RateLimitError to Ai::RateLimitError" do
      allow(mock_chat).to receive(:ask).and_raise(RubyLLM::RateLimitError.new(mock_response, "rate limited"))
      expect { client.ask("Hello") }.to raise_error(Ai::RateLimitError)
    end

    it "maps RubyLLM::UnauthorizedError to Ai::AuthenticationError" do
      allow(mock_chat).to receive(:ask).and_raise(RubyLLM::UnauthorizedError.new(mock_response, "bad key"))
      expect { client.ask("Hello") }.to raise_error(Ai::AuthenticationError)
    end

    it "maps RubyLLM::BadRequestError to Ai::InvalidRequestError" do
      allow(mock_chat).to receive(:ask).and_raise(RubyLLM::BadRequestError.new(mock_response, "bad request"))
      expect { client.ask("Hello") }.to raise_error(Ai::InvalidRequestError)
    end

    it "maps Timeout::Error to Ai::TimeoutError" do
      allow(mock_chat).to receive(:ask).and_raise(::Timeout::Error.new("timeout"))
      expect { client.ask("Hello") }.to raise_error(Ai::TimeoutError)
    end

    it "preserves original_error" do
      original = RubyLLM::RateLimitError.new(mock_response, "rate limited")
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
