# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::Clients::OpenAI do
  let(:prompt_class) do
    Class.new do
      include Ai::Promptable
      def system_prompt = "You are helpful."
      def provider = :openai
      def model = "gpt-4o"
    end
  end

  let(:prompt) { prompt_class.new }

  let(:success_body) do
    { "choices" => [{ "message" => { "content" => "Hello from OpenAI!" } }] }.to_json
  end

  let(:success_response) do
    instance_double(Net::HTTPOK, code: "200", body: success_body)
  end

  before do
    allow(Rails.application.credentials).to receive(:dig).with(:llm, :openai).and_return("sk-test")
    allow_any_instance_of(Net::HTTP).to receive(:request).and_return(success_response)
  end

  describe "#ask" do
    it "sends text and returns response string" do
      client = described_class.new(prompt)
      result = client.ask("Hello")
      expect(result).to eq("Hello from OpenAI!")
    end

    it "raises Ai::InvalidRequestError when content is blank" do
      no_content_class = Class.new do
        include Ai::Promptable
        def system_prompt = "You are helpful."
        def provider = :openai
        def model = "gpt-4o"
        def content = nil
      end
      client = described_class.new(no_content_class.new)
      expect { client.ask }.to raise_error(Ai::InvalidRequestError, /content is required/)
    end

    it "raises UnsupportedOperationError for file attachments" do
      client = described_class.new(prompt)
      expect { client.ask("Hello", with: "/file.pdf") }.to raise_error(Ai::UnsupportedOperationError)
    end
  end

  describe "HTTP error handling" do
    let(:client) { described_class.new(prompt) }

    it "maps 401 to Ai::AuthenticationError" do
      response = instance_double(Net::HTTPUnauthorized, code: "401", body: '{"error": "unauthorized"}')
      allow_any_instance_of(Net::HTTP).to receive(:request).and_return(response)
      expect { client.ask("Hello") }.to raise_error(Ai::AuthenticationError)
    end

    it "maps 403 to Ai::AuthenticationError" do
      response = instance_double(Net::HTTPForbidden, code: "403", body: '{"error": "forbidden"}')
      allow_any_instance_of(Net::HTTP).to receive(:request).and_return(response)
      expect { client.ask("Hello") }.to raise_error(Ai::AuthenticationError)
    end

    it "maps 429 to Ai::RateLimitError with retry_after" do
      response = instance_double(Net::HTTPTooManyRequests, code: "429", body: '{"error": "rate limited"}', :[] => "30")
      allow_any_instance_of(Net::HTTP).to receive(:request).and_return(response)

      expect { client.ask("Hello") }.to raise_error(Ai::RateLimitError) do |e|
        expect(e.retry_after).to eq(30)
      end
    end

    it "maps 400 to Ai::InvalidRequestError" do
      response = instance_double(Net::HTTPBadRequest, code: "400", body: '{"error": "bad request"}')
      allow_any_instance_of(Net::HTTP).to receive(:request).and_return(response)
      expect { client.ask("Hello") }.to raise_error(Ai::InvalidRequestError)
    end

    it "maps 404 to Ai::InvalidRequestError" do
      response = instance_double(Net::HTTPNotFound, code: "404", body: '{"error": "not found"}')
      allow_any_instance_of(Net::HTTP).to receive(:request).and_return(response)
      expect { client.ask("Hello") }.to raise_error(Ai::InvalidRequestError)
    end

    it "maps 422 to Ai::InvalidRequestError" do
      response = instance_double(Net::HTTPUnprocessableEntity, code: "422", body: '{"error": "unprocessable"}')
      allow_any_instance_of(Net::HTTP).to receive(:request).and_return(response)
      expect { client.ask("Hello") }.to raise_error(Ai::InvalidRequestError)
    end

    it "maps 500 to Ai::ConnectionError" do
      response = instance_double(Net::HTTPInternalServerError, code: "500", body: '{"error": "server error"}')
      allow_any_instance_of(Net::HTTP).to receive(:request).and_return(response)
      expect { client.ask("Hello") }.to raise_error(Ai::ConnectionError)
    end

    it "maps 502 to Ai::ConnectionError" do
      response = instance_double(Net::HTTPBadGateway, code: "502", body: '{"error": "bad gateway"}')
      allow_any_instance_of(Net::HTTP).to receive(:request).and_return(response)
      expect { client.ask("Hello") }.to raise_error(Ai::ConnectionError)
    end

    it "maps 503 to Ai::ConnectionError" do
      response = instance_double(Net::HTTPServiceUnavailable, code: "503", body: '{"error": "unavailable"}')
      allow_any_instance_of(Net::HTTP).to receive(:request).and_return(response)
      expect { client.ask("Hello") }.to raise_error(Ai::ConnectionError)
    end

    it "maps Timeout::Error to Ai::TimeoutError" do
      allow_any_instance_of(Net::HTTP).to receive(:request).and_raise(::Timeout::Error.new("timeout"))
      expect { client.ask("Hello") }.to raise_error(Ai::TimeoutError)
    end

    it "maps Net::OpenTimeout to Ai::TimeoutError" do
      allow_any_instance_of(Net::HTTP).to receive(:request).and_raise(Net::OpenTimeout.new("connect timeout"))
      expect { client.ask("Hello") }.to raise_error(Ai::TimeoutError)
    end

    it "maps Net::ReadTimeout to Ai::TimeoutError" do
      allow_any_instance_of(Net::HTTP).to receive(:request).and_raise(Net::ReadTimeout.new("read timeout"))
      expect { client.ask("Hello") }.to raise_error(Ai::TimeoutError)
    end

    it "does not double-wrap Ai::Error subclasses" do
      allow_any_instance_of(Net::HTTP).to receive(:request).and_raise(Ai::InvalidRequestError, "already wrapped")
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

  describe "credential validation" do
    it "raises AuthenticationError when API key missing" do
      allow(Rails.application.credentials).to receive(:dig).with(:llm, :openai).and_return(nil)
      expect { described_class.new(prompt) }.to raise_error(Ai::AuthenticationError, /not configured/)
    end
  end
end
