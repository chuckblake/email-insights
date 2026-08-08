# frozen_string_literal: true

Rails.application.config.middleware.use OmniAuth::Builder do
  provider :linkedin, Rails.application.credentials.dig(:linkedin, :client_id),
           Rails.application.credentials.dig(:linkedin, :client_secret),
           scope: "openid profile email"

  provider :google_oauth2, Rails.application.credentials.dig(:google, :client_id),
           Rails.application.credentials.dig(:google, :client_secret),
           scope: "email,profile"

  if Rails.env.development?
    provider :developer, fields: [:email], uid_field: :email
  end
end

OmniAuth.config.allowed_request_methods = [:post]
