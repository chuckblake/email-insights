# frozen_string_literal: true

class Api::V1::BaseController < ApplicationController
  include ApiAuthentication

  allow_unauthenticated_access
  skip_forgery_protection

  # Per-credential throttle so a single API key (or IP, pre-auth) can't hammer
  # the API. No-ops under the test null_store; backed by the configured cache
  # in real environments.
  rate_limit to: 300, within: 1.minute,
    by: -> { request.authorization.presence || request.remote_ip },
    with: -> { render_error(message: "Rate limit exceeded. Slow down and retry shortly.", status: :too_many_requests) }

  # Order matters: Rails matches `rescue_from` handlers most-recently-declared
  # first, so least-specific must be declared first. The StandardError net is a
  # deliberate, scoped exception to the no-rescue-in-controllers rule — the
  # API's JSON-envelope contract requires that even unhandled exceptions return
  # `{ ok: false, ... }` instead of an HTML error page.
  rescue_from StandardError, with: :render_unexpected_api_error
  rescue_from ActiveRecord::RecordNotFound, with: :render_record_not_found

  private

  def current_user
    Current.api_user
  end

  def render_ok(result:)
    render json: { ok: true, result: result }
  end

  def render_error(message:, status: :unprocessable_entity)
    render json: { ok: false, error: message }, status: status
  end

  def render_record_not_found
    render_error(message: "Not found.", status: :not_found)
  end

  def render_unexpected_api_error(exception)
    Rails.logger.error(
      "Api error in #{controller_name}##{action_name}: #{exception.class}: #{exception.message}"
    )
    Sentry.capture_exception(exception) if defined?(Sentry)
    render_error(message: "Internal server error.", status: :internal_server_error)
  end
end
