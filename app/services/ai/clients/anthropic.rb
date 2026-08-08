# frozen_string_literal: true

class Ai::Clients::Anthropic
  # Budget guard + AiCall ledger around every #ask (see Ai::Instrumentation).
  prepend Ai::Instrumentation

  attr_reader :prompt

  def initialize(prompt)
    @prompt = prompt
    @api_key = Rails.application.credentials.dig(:llm, :anthropic)
    raise Ai::AuthenticationError, "Anthropic API key not configured" if @api_key.blank?
  end

  def ask(text = nil, with: nil)
    content = text || prompt.content
    raise Ai::InvalidRequestError, "Prompt content is required" if content.blank?

    Rails.logger.info "[Ai::Clients::Anthropic] model=#{prompt.model} prompt_length=#{content.length}"

    messages = [{ role: "user", content: build_message_content(content, with) }]
    params = { model: prompt.model, max_tokens: 4096, messages: messages }
    params[:system] = prompt.system_prompt if prompt.system_prompt
    params[:temperature] = prompt.temperature if prompt.temperature

    response = sdk_client.messages.create(**params)
    capture_ai_usage(**usage_from(response))
    extract_content(response)
  rescue Ai::Error
    raise
  rescue ::Timeout::Error => e
    raise Ai::TimeoutError.new("Anthropic request timed out", original_error: e)
  rescue Anthropic::Errors::RateLimitError => e
    raise Ai::RateLimitError.new(e.message, original_error: e)
  rescue Anthropic::Errors::AuthenticationError => e
    raise Ai::AuthenticationError.new(e.message, original_error: e)
  rescue Anthropic::Errors::PermissionDeniedError => e
    raise Ai::AuthenticationError.new(e.message, original_error: e)
  rescue Anthropic::Errors::BadRequestError => e
    raise Ai::InvalidRequestError.new(e.message, original_error: e)
  rescue Anthropic::Errors::InternalServerError => e
    raise Ai::ConnectionError.new(e.message, original_error: e)
  rescue Anthropic::Errors::APITimeoutError => e
    raise Ai::TimeoutError.new(e.message, original_error: e)
  rescue Anthropic::Errors::APIConnectionError => e
    raise Ai::ConnectionError.new(e.message, original_error: e)
  rescue Anthropic::Errors::APIError => e
    raise Ai::ExecutionError.new("Anthropic API error: #{e.message}", original_error: e)
  end

  def client
    sdk_client
  end

  def new_chat
    raise Ai::UnsupportedOperationError,
      "new_chat is not supported on Anthropic SDK client. Use RubyLLM provider."
  end

  def load_chat(_record)
    raise Ai::UnsupportedOperationError,
      "load_chat is not supported on Anthropic SDK client. Use RubyLLM provider."
  end

  private

  def sdk_client
    @sdk_client ||= ::Anthropic::Client.new(api_key: @api_key)
  end

  # Build message content array. Supports:
  # - Plain text: "Analyze this"
  # - PDF via URL: with: { url: "https://..." }
  # - PDF via base64: with: { base64: "...", media_type: "application/pdf" }
  # - PDF via URL with caching: with: { url: "https://...", cache: true }
  def build_message_content(text, attachment)
    return text if attachment.nil?

    blocks = []

    case attachment
    when Hash
      blocks << build_document_block(attachment)
    when String
      blocks << { type: "document", source: { type: "url", url: attachment } }
    else
      raise Ai::InvalidRequestError, "Unsupported attachment type: #{attachment.class}"
    end

    blocks << { type: "text", text: text }
    blocks
  end

  def build_document_block(opts)
    block = { type: "document" }

    if opts[:url]
      block[:source] = { type: "url", url: opts[:url] }
    elsif opts[:base64]
      block[:source] = {
        type: "base64",
        media_type: opts[:media_type] || "application/pdf",
        data: opts[:base64]
      }
    else
      raise Ai::InvalidRequestError, "Attachment must include :url or :base64"
    end

    block[:cache_control] = { type: "ephemeral" } if opts[:cache]
    block
  end

  # Token usage from the SDK response for the AiCall ledger. Nulls when the
  # response carries no usage data — never estimated.
  def usage_from(response)
    usage = response.usage if response.respond_to?(:usage)
    {
      input_tokens: usage.respond_to?(:input_tokens) ? usage.input_tokens : nil,
      output_tokens: usage.respond_to?(:output_tokens) ? usage.output_tokens : nil
    }
  end

  def extract_content(response)
    text = response.content&.first&.text
    raise Ai::ExecutionError, "Anthropic returned empty response" if text.blank?

    Rails.logger.info "[Ai::Clients::Anthropic] response_length=#{text.length}"
    text
  end
end
