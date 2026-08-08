# frozen_string_literal: true

require "vcr"

VCR.configure do |config|
  config.cassette_library_dir = Rails.root.join("spec/cassettes").to_s
  config.hook_into :faraday, :webmock
  config.ignore_localhost = true
  config.configure_rspec_metadata!

  # Filter sensitive API keys from cassettes
  config.filter_sensitive_data("<OPENAI_API_KEY>") do
    Rails.application.credentials.dig(:llm, :openai)
  end

  config.filter_sensitive_data("<ANTHROPIC_API_KEY>") do
    Rails.application.credentials.dig(:llm, :anthropic)
  end

  config.filter_sensitive_data("<STRIPE_SECRET_KEY>") do
    Rails.application.credentials.dig(:stripe, :secret_key)
  end

  config.default_cassette_options = {
    record: :once,
    match_requests_on: [:method, :uri, :body]
  }
end
