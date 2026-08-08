# frozen_string_literal: true

require "net/http"
require "json"
require "uri"

class Ai::Clients::OpenAI
  # Budget guard + AiCall ledger around every #ask (see Ai::Instrumentation).
  prepend Ai::Instrumentation

  BASE_URL = "https://api.openai.com/v1"

  attr_reader :prompt

  def initialize(prompt)
    @prompt = prompt
    @api_key = Rails.application.credentials.dig(:llm, :openai)
    raise Ai::AuthenticationError, "OpenAI API key not configured" if @api_key.blank?
  end

  def ask(text = nil, with: nil)
    content = text || prompt.content
    raise Ai::InvalidRequestError, "Prompt content is required" if content.blank?
    raise Ai::UnsupportedOperationError, "File attachments not supported on direct OpenAI client. Use RubyLLM provider." if with.present?

    Rails.logger.info "[Ai::Clients::OpenAI] model=#{prompt.model} prompt_length=#{content.length}"

    messages = []
    messages << { role: "system", content: prompt.system_prompt } if prompt.system_prompt
    messages << { role: "user", content: content }

    body = { model: prompt.model, messages: messages }
    body[:temperature] = prompt.temperature if prompt.temperature

    result = request(:post, "/chat/completions", body: body)
    # Tokens for the AiCall ledger — null when absent, never estimated.
    capture_ai_usage(
      input_tokens: result.dig("usage", "prompt_tokens"),
      output_tokens: result.dig("usage", "completion_tokens")
    )
    extract_content(result)
  rescue Ai::Error
    raise
  rescue ::Timeout::Error, Net::OpenTimeout, Net::ReadTimeout => e
    raise Ai::TimeoutError.new("OpenAI request timed out", original_error: e)
  end

  def request(method, path, body: nil, params: nil)
    uri = URI.parse("#{BASE_URL}#{path}")
    uri.query = URI.encode_www_form(params) if params

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.read_timeout = 120

    req = build_http_request(method, uri, body)
    response = http.request(req)
    handle_response(response)
  end

  def client
    self
  end

  def new_chat
    raise Ai::UnsupportedOperationError,
      "new_chat is not supported on OpenAI client. Use RubyLLM provider."
  end

  def load_chat(_record)
    raise Ai::UnsupportedOperationError,
      "load_chat is not supported on OpenAI client. Use RubyLLM provider."
  end

  private

  def build_http_request(method, uri, body)
    req = case method
    when :get then Net::HTTP::Get.new(uri.request_uri)
    when :post then Net::HTTP::Post.new(uri.request_uri)
    when :delete then Net::HTTP::Delete.new(uri.request_uri)
    else raise ArgumentError, "Unsupported HTTP method: #{method}"
    end

    req["Authorization"] = "Bearer #{@api_key}"
    if body
      req["Content-Type"] = "application/json"
      req.body = body.to_json
    end
    req
  end

  def handle_response(response)
    case response.code.to_i
    when 200..299 then JSON.parse(response.body)
    when 401 then raise Ai::AuthenticationError, "OpenAI authentication failed"
    when 403 then raise Ai::AuthenticationError, "OpenAI permission denied"
    when 429
      retry_after = response["retry-after"]&.to_i
      raise Ai::RateLimitError.new("OpenAI rate limit exceeded", retry_after: retry_after)
    when 400, 404, 422
      error_body = JSON.parse(response.body) rescue { "error" => response.body }
      raise Ai::InvalidRequestError, "OpenAI request error #{response.code}: #{error_body}"
    when 500..599
      raise Ai::ConnectionError, "OpenAI server error #{response.code}"
    else
      error_body = JSON.parse(response.body) rescue { "error" => response.body }
      raise Ai::ExecutionError, "OpenAI API error #{response.code}: #{error_body}"
    end
  end

  def extract_content(result)
    text = result.dig("choices", 0, "message", "content")
    raise Ai::ExecutionError, "OpenAI returned empty response" if text.blank?

    Rails.logger.info "[Ai::Clients::OpenAI] response_length=#{text.length}"
    text
  end
end
