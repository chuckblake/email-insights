# frozen_string_literal: true

require "posthog"

POSTHOG_CLIENT = if Rails.application.credentials.dig(:posthog, :api_key).present?
  PostHog::Client.new(
    api_key: Rails.application.credentials.dig(:posthog, :api_key),
    host: Rails.application.credentials.dig(:posthog, :host) || "https://us.i.posthog.com",
    on_error: proc { |_status, msg| Rails.logger.warn("PostHog error: #{msg}") }
  )
end
