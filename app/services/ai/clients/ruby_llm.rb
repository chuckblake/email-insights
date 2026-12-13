# frozen_string_literal: true

class Ai::Clients::RubyLLM
  # Budget guard + AiCall ledger around every #ask (see Ai::Instrumentation).
  prepend Ai::Instrumentation

  attr_reader :prompt

  def initialize(prompt)
    @prompt = prompt
  end

  def ask(text = nil, with: nil, schema: nil)
    content = text || prompt.content
    raise Ai::InvalidRequestError, "Prompt content is required" if content_blank?(content)

    log_request(content)
    chat = build_ephemeral_chat
    chat.with_schema(schema) if schema
    if content.is_a?(Ai::Client::CachedContent)
      stage_cached_source(chat, content.source)
      content = content.prompt
    end
    message = with ? chat.ask(content, with: with) : chat.ask(content)
    capture_ai_usage(**usage_from(message))
    extract_content(message)
  rescue Ai::Error
    raise
  rescue ::Timeout::Error => e
    raise Ai::TimeoutError.new("Request timed out", original_error: e)
  rescue RubyLLM::Error => e
    raise map_error(e)
  end

  def new_chat
    if prompt.persisted_chat?
      return load_chat(prompt.chat)
    end

    if prompt.new_chat?
      chat_record = create_chat_record
      apply_chat_config(chat_record)
      return chat_record
    end

    build_ephemeral_chat
  end

  def load_chat(record)
    record
  end

  private

  def build_ephemeral_chat
    ::RubyLLM.chat(model: prompt.model).tap do |chat|
      chat.with_temperature(prompt.temperature) if prompt.temperature
      chat.with_instructions(prompt.system_prompt) if prompt.system_prompt
      chat.with_tools(*prompt.tools) if prompt.tools.any?
    end
  end

  # Ai::Client.cached_content: add the source as its own user message without
  # requesting a completion, so the question asked next follows it in the one
  # request. For an Anthropic model the source is marked with
  # Message#cache_until_here, so Anthropic caches the request up to and
  # including it and the question stays outside the cached prefix. Other
  # providers get the same messages unmarked: no cache marks or cache requests.
  def stage_cached_source(chat, source)
    attributes = source.is_a?(::RubyLLM::Attachment) ? { content: nil, attachments: [source] } : { content: source }
    message = ::RubyLLM::Message.new(role: :user, **attributes)
    message = message.cache_until_here if anthropic_model?(chat)
    chat.add_message(message)
  end

  # The provider RubyLLM resolved the chat's model to, not this adapter's
  # ledger name (ruby_llm).
  def anthropic_model?(chat)
    chat.model&.provider.to_s == "anthropic"
  end

  def create_chat_record
    chat_model = resolve_chat_model
    chat_model.create!(
      model: prompt.model,
      user: prompt.user
    )
  end

  def apply_chat_config(chat_record)
    chat_record.with_instructions(prompt.system_prompt) if prompt.system_prompt
    chat_record.with_tools(*prompt.tools) if prompt.tools.any?
    chat_record
  end

  def resolve_chat_model
    Object.const_get("Chat")
  rescue NameError
    raise Ai::ExecutionError,
      "Chat model not found. Run `rails g ruby_llm:install` to create it."
  end

  # Token usage from the RubyLLM message for the AiCall ledger. Nulls when the
  # message carries no usage data — never estimated.
  def usage_from(message)
    tokens = message.tokens
    { input_tokens: tokens&.input, output_tokens: tokens&.output }
  end

  def extract_content(message)
    raise Ai::ExecutionError, "LLM returned empty response" if message.blank?
    content = message.content
    Rails.logger.info "[Ai::Clients::RubyLLM] response_length=#{content.length}"
    content
  end

  def content_blank?(content)
    return content.blank? if content.respond_to?(:blank?)

    content.nil?
  end

  def log_request(content)
    length = content.respond_to?(:length) ? content.length : "raw_content"
    Rails.logger.info "[Ai::Clients::RubyLLM] model=#{prompt.model} prompt_length=#{length}"
  end

  def map_error(error)
    case error
    when RubyLLM::RateLimitError
      Ai::RateLimitError.new(error.message, original_error: error)
    when RubyLLM::UnauthorizedError
      Ai::AuthenticationError.new(error.message, original_error: error)
    when RubyLLM::BadRequestError
      Ai::InvalidRequestError.new(error.message, original_error: error)
    when RubyLLM::ContextLengthExceededError
      Ai::ModelError.new(error.message, original_error: error)
    when RubyLLM::ServerError, RubyLLM::ServiceUnavailableError
      Ai::ConnectionError.new(error.message, original_error: error)
    else
      Ai::ExecutionError.new("AI execution failed: #{error.message}", original_error: error)
    end
  end
end
