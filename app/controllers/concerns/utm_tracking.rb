# frozen_string_literal: true

module UtmTracking
  extend ActiveSupport::Concern

  UTM_PARAMS = %w[utm_source utm_medium utm_campaign utm_term utm_content].freeze

  included do
    before_action :capture_utm_params
  end

  private

  def capture_utm_params
    utm_data = params.slice(*UTM_PARAMS).permit(*UTM_PARAMS).to_h
    return if utm_data.blank?

    # Last-touch attribution — 30-day cookie
    cookies[:utm] = {
      value: utm_data.to_json,
      expires: 30.days.from_now,
      httponly: true
    }
  end

  def utm_params
    return {} unless cookies[:utm]
    JSON.parse(cookies[:utm])
  rescue JSON::ParserError
    {}
  end
end
