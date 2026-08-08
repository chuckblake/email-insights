# frozen_string_literal: true

class Ai::Client
  DEFAULT_MODEL = "claude-haiku-4-5"

  def self.from_prompt(prompt)
    case prompt.provider
    when :ruby_llm
      Ai::Clients::RubyLLM.new(prompt)
    when :anthropic
      Ai::Clients::Anthropic.new(prompt)
    when :openai
      Ai::Clients::OpenAI.new(prompt)
    else
      raise Ai::InvalidRequestError, "Unknown provider: #{prompt.provider}"
    end
  end

  # account/user attribute the AiCall ledger row for every dispatch (and the
  # account drives the Ai::Budget guard); purpose names the call site in the
  # ledger (e.g. "summarize"). All three are optional.
  def self.from_rubyllm(model: DEFAULT_MODEL, temperature: nil, user: nil, chat: nil, system_prompt: nil, tools: [], account: nil, purpose: nil)
    prompt = build_inline_prompt(
      provider: :ruby_llm, model: model, temperature: temperature,
      system_prompt: system_prompt, tools: tools, user: user, chat: chat,
      account: account, purpose: purpose
    )
    Ai::Clients::RubyLLM.new(prompt)
  end

  def self.from_anthropic(model: "claude-sonnet-4", temperature: nil, system_prompt: nil, user: nil, account: nil, purpose: nil)
    prompt = build_inline_prompt(
      provider: :anthropic, model: model, temperature: temperature,
      system_prompt: system_prompt, user: user, account: account, purpose: purpose
    )
    Ai::Clients::Anthropic.new(prompt)
  end

  def self.from_openai(model: "gpt-4o", temperature: nil, system_prompt: nil, user: nil, account: nil, purpose: nil)
    prompt = build_inline_prompt(
      provider: :openai, model: model, temperature: temperature,
      system_prompt: system_prompt, user: user, account: account, purpose: purpose
    )
    Ai::Clients::OpenAI.new(prompt)
  end

  def self.from_prompt_engine(slug, variables = {}, provider: :ruby_llm, user: nil, system_prompt: nil, account: nil, purpose: nil)
    prompt = build_prompt_engine_prompt(
      slug: slug, variables: variables, provider: provider,
      user: user, system_prompt: system_prompt, account: account, purpose: purpose
    )
    from_prompt(prompt)
  end

  def self.ask(text, model: DEFAULT_MODEL, temperature: nil, with: nil, account: nil, user: nil, purpose: nil)
    from_rubyllm(model: model, temperature: temperature, account: account, user: user, purpose: purpose).ask(text, with: with)
  end

  # Build a Content::Raw with prompt caching for Anthropic models.
  # The cached_content is sent first with cache_control, followed by the prompt.
  # First request = cache WRITE (1.25x cost), subsequent = cache READ (0.1x cost).
  #
  # Usage:
  #   content = Ai::Client.cached_content(large_text, prompt: "Analyze for revenue metrics")
  #   Ai::Client.from_rubyllm(model: "claude-sonnet-4-5").ask(content)
  #
  # With a document URL:
  #   content = Ai::Client.cached_content(url: pdf_url, prompt: "Extract data")
  #   Ai::Client.from_rubyllm(model: "claude-sonnet-4-5").ask(content)
  def self.cached_content(text = nil, url: nil, prompt:)
    blocks = []

    if url
      blocks << { type: "document", source: { type: "url", url: url }, cache_control: { type: "ephemeral" } }
    elsif text
      blocks << { type: "text", text: text, cache_control: { type: "ephemeral" } }
    else
      raise Ai::InvalidRequestError, "cached_content requires text or url"
    end

    blocks << { type: "text", text: prompt }

    RubyLLM::Content::Raw.new(blocks)
  end

  private_class_method def self.build_inline_prompt(provider:, model:, temperature: nil, system_prompt: nil, tools: [], user: nil, chat: nil, account: nil, purpose: nil)
    InlinePrompt.new(
      provider: provider, model: model, temperature: temperature,
      system_prompt_text: system_prompt, tools: tools, user: user, chat: chat,
      account: account, purpose: purpose
    )
  end

  private_class_method def self.build_prompt_engine_prompt(slug:, variables:, provider:, user:, system_prompt:, account: nil, purpose: nil)
    PromptEnginePrompt.new(
      slug: slug, variables: variables, provider: provider,
      user: user, system_prompt_text: system_prompt,
      account: account, purpose: purpose
    )
  end

  # Anonymous prompt for direct factory methods (no subclass needed)
  class InlinePrompt
    include Ai::Promptable

    def initialize(provider:, model:, temperature: nil, system_prompt_text: nil, tools: [], user: nil, chat: nil, account: nil, purpose: nil)
      @_provider = provider
      @_model = model
      @_temperature = temperature
      @_system_prompt = system_prompt_text
      @_tools = tools
      @_purpose = purpose
      @user = user
      @chat = chat
      @account = account
    end

    def system_prompt = @_system_prompt
    def provider = @_provider
    def model = @_model || Ai::Client::DEFAULT_MODEL
    def temperature = @_temperature
    def tools = @_tools
    def purpose = @_purpose || "ad_hoc"
  end

  # Anonymous prompt for PromptEngine factory method
  class PromptEnginePrompt
    include Ai::Promptable

    def initialize(slug:, variables:, provider:, user:, system_prompt_text: nil, account: nil, purpose: nil)
      @_slug = slug
      @_provider = provider
      @_system_prompt = system_prompt_text
      @_prompt_engine_variables = variables
      @_purpose = purpose
      @user = user
      @account = account
    end

    def system_prompt = @_system_prompt || rendered&.system_message
    def provider = @_provider
    def prompt_engine_slug = @_slug
    def prompt_engine_variables = @_prompt_engine_variables || {}
    def purpose = @_purpose || "prompt_engine.#{@_slug}"
  end
end
