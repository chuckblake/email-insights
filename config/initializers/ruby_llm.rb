# frozen_string_literal: true

RubyLLM.configure do |config|
  config.openai_api_key = Rails.application.credentials.dig(:llm, :openai) || ENV["OPENAI_API_KEY"]
  config.anthropic_api_key = Rails.application.credentials.dig(:llm, :anthropic) || ENV["ANTHROPIC_API_KEY"]
  config.request_timeout = 240
  config.log_level = Rails.env.development? ? :debug : :warn
  config.default_model = "gpt-5.4" # Keep the existing demo chat default.

  # In test env, provide placeholder keys so acts_as_chat model resolution
  # doesn't raise ConfigurationError when no real keys are configured.
  if Rails.env.test?
    config.openai_api_key ||= "test-placeholder"
    config.anthropic_api_key ||= "test-placeholder"
  end
end
