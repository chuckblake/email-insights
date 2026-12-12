# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::Clients::Anthropic do
  let(:prompt_class) do
    Class.new do
      include Ai::Promptable
      def system_prompt = "You are helpful."
      def provider = :anthropic
      def model = "claude-sonnet-4"
    end
  end

  let(:prompt) { prompt_class.new }

  let(:mock_sdk_client) { instance_double(Anthropic::Client) }
  let(:mock_messages) { double("Messages") }
  let(:mock_text_block) { double("TextBlock", text: "Hello from Anthropic!") }
  let(:mock_response) { double("Response", content: [mock_text_block]) }

  before do
    allow(Rails.application.credentials).to receive(:dig).with(:llm, :anthropic).and_return("sk-ant-test")
    allow(Anthropic::Client).to receive(:new).and_return(mock_sdk_client)
    allow(mock_sdk_client).to receive(:messages).and_return(mock_messages)
    allow(mock_messages).to receive(:create).and_return(mock_response)
  end

  describe "#ask" do
    it "sends text and returns response string" do
      client = described_class.new(prompt)
      result = client.ask("Hello")
      expect(result).to eq("Hello from Anthropic!")
    end

    it "passes system prompt as system: param" do
      client = described_class.new(prompt)
      client.ask("Hello")
      expect(mock_messages).to have_received(:create).with(hash_including(system: "You are helpful."))
    end

    it "raises Ai::InvalidRequestError when content is blank" do
      no_content_class = Class.new do
        include Ai::Promptable
        def system_prompt = "You are helpful."
        def provider = :anthropic
        def model = "claude-sonnet-4"
        def content = nil
      end
      client = described_class.new(no_content_class.new)
      expect { client.ask }.to raise_error(Ai::InvalidRequestError, /content is required/)
    end

    it "sends plain text as string content when no attachment" do
      client = described_class.new(prompt)
      client.ask("Hello")
      expect(mock_messages).to have_received(:create).with(
        hash_including(messages: [{ role: "user", content: "Hello" }])
      )
    end
  end

  describe "PDF/document attachments" do
    it "sends document block with URL attachment" do
      client = described_class.new(prompt)
      client.ask("Analyze this", with: { url: "https://example.com/doc.pdf" })

      expect(mock_messages).to have_received(:create).with(
        hash_including(messages: [{ role: "user", content: [
          { type: "document", source: { type: "url", url: "https://example.com/doc.pdf" } },
          { type: "text", text: "Analyze this" }
        ] }])
      )
    end

    it "sends document block with URL string shorthand" do
      client = described_class.new(prompt)
      client.ask("Analyze this", with: "https://example.com/doc.pdf")

      expect(mock_messages).to have_received(:create).with(
        hash_including(messages: [{ role: "user", content: [
          { type: "document", source: { type: "url", url: "https://example.com/doc.pdf" } },
          { type: "text", text: "Analyze this" }
        ] }])
      )
    end

    it "sends document block with base64 attachment" do
      client = described_class.new(prompt)
      client.ask("Analyze", with: { base64: "AQID", media_type: "application/pdf" })

      expect(mock_messages).to have_received(:create).with(
        hash_including(messages: [{ role: "user", content: [
          { type: "document", source: { type: "base64", media_type: "application/pdf", data: "AQID" } },
          { type: "text", text: "Analyze" }
        ] }])
      )
    end

    it "includes cache_control when cache: true" do
      client = described_class.new(prompt)
      client.ask("Analyze", with: { url: "https://example.com/doc.pdf", cache: true })

      expect(mock_messages).to have_received(:create).with(
        hash_including(messages: [{ role: "user", content: [
          { type: "document", source: { type: "url", url: "https://example.com/doc.pdf" }, cache_control: { type: "ephemeral" } },
          { type: "text", text: "Analyze" }
        ] }])
      )
    end

    it "defaults base64 media_type to application/pdf" do
      client = described_class.new(prompt)
      client.ask("Analyze", with: { base64: "AQID" })

      expect(mock_messages).to have_received(:create).with(
        hash_including(messages: [{ role: "user", content: [
          { type: "document", source: { type: "base64", media_type: "application/pdf", data: "AQID" } },
          { type: "text", text: "Analyze" }
        ] }])
      )
    end

    it "raises on invalid attachment hash" do
      client = described_class.new(prompt)
      expect { client.ask("Hello", with: { foo: "bar" }) }.to raise_error(Ai::InvalidRequestError, /must include :url or :base64/)
    end

    it "raises on unsupported attachment type" do
      client = described_class.new(prompt)
      expect { client.ask("Hello", with: 123) }.to raise_error(Ai::InvalidRequestError, /Unsupported attachment type/)
    end
  end

  describe "error mapping" do
    let(:client) { described_class.new(prompt) }

    it "maps Anthropic::Errors::RateLimitError to Ai::RateLimitError" do
      allow(mock_messages).to receive(:create).and_raise(anthropic_error(Anthropic::Errors::RateLimitError, 429))
      expect { client.ask("Hello") }.to raise_error(Ai::RateLimitError)
    end

    it "maps Anthropic::Errors::AuthenticationError to Ai::AuthenticationError" do
      allow(mock_messages).to receive(:create).and_raise(anthropic_error(Anthropic::Errors::AuthenticationError, 401))
      expect { client.ask("Hello") }.to raise_error(Ai::AuthenticationError)
    end

    it "maps Anthropic::Errors::PermissionDeniedError to Ai::AuthenticationError" do
      allow(mock_messages).to receive(:create).and_raise(anthropic_error(Anthropic::Errors::PermissionDeniedError, 403))
      expect { client.ask("Hello") }.to raise_error(Ai::AuthenticationError)
    end

    it "maps Anthropic::Errors::BadRequestError to Ai::InvalidRequestError" do
      allow(mock_messages).to receive(:create).and_raise(anthropic_error(Anthropic::Errors::BadRequestError, 400))
      expect { client.ask("Hello") }.to raise_error(Ai::InvalidRequestError)
    end

    it "maps Anthropic::Errors::InternalServerError to Ai::ConnectionError" do
      allow(mock_messages).to receive(:create).and_raise(anthropic_error(Anthropic::Errors::InternalServerError, 500))
      expect { client.ask("Hello") }.to raise_error(Ai::ConnectionError)
    end

    it "maps Anthropic::Errors::APIConnectionError to Ai::ConnectionError" do
      allow(mock_messages).to receive(:create).and_raise(anthropic_error(Anthropic::Errors::APIConnectionError, nil))
      expect { client.ask("Hello") }.to raise_error(Ai::ConnectionError)
    end

    it "maps Anthropic::Errors::APITimeoutError to Ai::TimeoutError" do
      allow(mock_messages).to receive(:create).and_raise(anthropic_error(Anthropic::Errors::APITimeoutError, nil))
      expect { client.ask("Hello") }.to raise_error(Ai::TimeoutError)
    end

    it "maps Timeout::Error to Ai::TimeoutError" do
      allow(mock_messages).to receive(:create).and_raise(::Timeout::Error.new("timed out"))
      expect { client.ask("Hello") }.to raise_error(Ai::TimeoutError)
    end

    it "maps unknown Anthropic::Errors::APIError to Ai::ExecutionError" do
      allow(mock_messages).to receive(:create).and_raise(anthropic_error(Anthropic::Errors::ConflictError, 409))
      expect { client.ask("Hello") }.to raise_error(Ai::ExecutionError)
    end

    it "preserves original_error" do
      original = anthropic_error(Anthropic::Errors::RateLimitError, 429)
      allow(mock_messages).to receive(:create).and_raise(original)

      expect { client.ask("Hello") }.to raise_error(Ai::RateLimitError) do |e|
        expect(e.original_error).to eq(original)
      end
    end

    it "does not double-wrap Ai::Error subclasses" do
      allow(mock_messages).to receive(:create).and_raise(Ai::InvalidRequestError, "already wrapped")
      expect { client.ask("Hello") }.to raise_error(Ai::InvalidRequestError, "already wrapped")
    end
  end

  describe "#new_chat" do
    it "raises UnsupportedOperationError" do
      client = described_class.new(prompt)
      expect { client.new_chat }.to raise_error(Ai::UnsupportedOperationError)
    end
  end

  describe "#load_chat" do
    it "raises UnsupportedOperationError" do
      client = described_class.new(prompt)
      expect { client.load_chat(double) }.to raise_error(Ai::UnsupportedOperationError)
    end
  end

  describe "#client" do
    it "returns raw Anthropic::Client" do
      client = described_class.new(prompt)
      expect(client.client).to eq(mock_sdk_client)
    end
  end

  describe "credential validation" do
    it "raises AuthenticationError when API key missing" do
      allow(Rails.application.credentials).to receive(:dig).with(:llm, :anthropic).and_return(nil)
      expect { described_class.new(prompt) }.to raise_error(Ai::AuthenticationError, /not configured/)
    end
  end

  def anthropic_error(klass, status)
    url = URI("https://api.anthropic.com/v1/messages")
    klass.new(url: url, status: status, body: nil, headers: {}, request: nil, response: nil)
  end
end
