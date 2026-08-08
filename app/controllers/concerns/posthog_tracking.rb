# frozen_string_literal: true

module PosthogTracking
  extend ActiveSupport::Concern

  private

  def track_server_event(event, properties = {})
    return unless defined?(POSTHOG_CLIENT) && POSTHOG_CLIENT

    distinct_id = current_user&.global_uuid || "anonymous-#{request.remote_ip}"

    POSTHOG_CLIENT.capture(
      distinct_id: distinct_id,
      event: event,
      properties: properties.merge(
        source: "server",
        environment: Rails.env
      )
    )
  end
end
