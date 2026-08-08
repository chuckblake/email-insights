# frozen_string_literal: true

# Mixin for prompt POROs. Include this in any class that needs to work
# with Ai::Client.from_prompt.
#
# Static config uses the class-level DSL. Dynamic content uses instance method overrides.
#
# With PromptEngine (system_prompt and content come from the database automatically):
#
#   class Ai::Prompt::MyAnalysis
#     include Ai::Promptable
#
#     model "claude-sonnet-4-5"
#     temperature 0.3
#     prompt_engine_slug "my-analysis"
#
#     def initialize(data:)
#       @data = data
#     end
#   end
#
# Without PromptEngine (override system_prompt and/or content directly):
#
#   class Ai::Prompt::SimpleSummarizer
#     include Ai::Promptable
#
#     model "claude-haiku-4-5"
#
#     def initialize(text:)
#       @text = text
#     end
#
#     def system_prompt = "You are a concise summarizer."
#     def content = @text
#   end
#
# With prompt caching (PORO handles caching structure in content):
#
#   class Ai::Prompt::CategoryAnalysis
#     include Ai::Promptable
#
#     model "claude-sonnet-4-5"
#     prompt_engine_slug "category-analysis"
#     cache_content true
#
#     def content  # override to handle caching
#       Ai::Client.cached_content(large_text, prompt: question)
#     end
#   end
#
module Ai::Promptable
  extend ActiveSupport::Concern

  # account attributes the AiCall ledger row (and drives Ai::Budget) — set it
  # when the call is made on behalf of a tenant. When only user is set, the
  # ledger resolves the account from the user.
  attr_accessor :user, :chat, :account

  # Class-level DSL — static configuration, like has_many or queue_as
  class_methods do
    def model(value = nil)
      @_model = value if value
      @_model
    end

    def temperature(value = nil)
      @_temperature = value if value
      @_temperature
    end

    def provider(value = nil)
      @_provider = value if value
      @_provider
    end

    def prompt_engine_slug(value = nil)
      @_prompt_engine_slug = value if value
      @_prompt_engine_slug
    end

    # Ledger purpose for AiCall rows, e.g. `purpose "summarize"`.
    # Defaults to the underscored class name (dots for nesting).
    def purpose(value = nil)
      @_purpose = value if value
      @_purpose
    end

    def cache_content(value = true)
      @_cache_content = value
    end
  end

  # Instance readers — PromptEngine overrides class config, class config overrides defaults

  def provider = self.class.provider || :ruby_llm
  def model = rendered&.model || self.class.model || "claude-haiku-4-5"
  def temperature = rendered&.temperature || self.class.temperature
  def prompt_engine_slug = self.class.prompt_engine_slug
  def cache_content? = !!self.class.instance_variable_get(:@_cache_content)
  def purpose = self.class.purpose || derived_purpose
  def derived_purpose = self.class.name&.underscore&.tr("/", ".") || "ad_hoc"

  # System prompt: from PromptEngine if slug is set, otherwise must be overridden.
  # Raises if called without PromptEngine and without an override — means a dev
  # forgot to define it on their prompt class.
  def system_prompt
    if prompt_engine_slug
      rendered&.system_message
    else
      raise NotImplementedError,
        "#{self.class.name}#system_prompt must be defined. Either set `prompt_engine_slug` " \
        "to load from PromptEngine, or override `system_prompt` with a string."
    end
  end

  # Content: from PromptEngine if slug is set, otherwise must be overridden.
  # Raises if called without PromptEngine and without an override.
  def content
    if prompt_engine_slug
      rendered&.content
    else
      raise NotImplementedError,
        "#{self.class.name}#content must be defined. Either set `prompt_engine_slug` " \
        "to load from PromptEngine, or override `content` in your prompt class."
    end
  end

  def tools = []
  def prompt_engine_variables = {}

  # PromptEngine integration

  def rendered
    return nil unless prompt_engine_slug

    @rendered ||= PromptEngine.render(prompt_engine_slug, prompt_engine_variables)
  end

  # Query methods used by Ai::Clients::RubyLLM

  def ephemeral? = user.nil? && chat.nil?
  def persisted_chat? = !chat.nil?
  def new_chat? = !user.nil? && chat.nil?
  def uses_prompt_engine? = !prompt_engine_slug.nil?
end
