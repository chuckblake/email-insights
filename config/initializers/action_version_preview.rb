# frozen_string_literal: true

ActionVersionPreview.configure do |config|
  # Access control for variant preview switcher.
  # Dev/test + staff in production.
  config.access_check = ->(controller) {
    Rails.env.development? ||
    Rails.env.test? ||
    controller.current_user&.staff?
  }
end
