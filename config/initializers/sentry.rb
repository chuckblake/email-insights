# frozen_string_literal: true

if Rails.env.production? || Rails.env.staging?
  Sentry.init do |config|
    config.dsn = Rails.application.credentials.dig(:sentry, :dsn)
    config.breadcrumbs_logger = [:active_support_logger, :http_logger]
    config.traces_sample_rate = 0.1
    config.environment = Rails.env
    config.enabled_environments = %w[production staging]
  end
end
