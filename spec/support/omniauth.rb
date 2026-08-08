OmniAuth.config.test_mode = true
OmniAuth.config.silence_get_warning = true

module OmniauthHelpers
  def mock_google_oauth(email: "oauth@example.com", uid: "google-123", first_name: "OAuth", last_name: "User")
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: "google_oauth2",
      uid: uid,
      info: {
        email: email,
        first_name: first_name,
        last_name: last_name,
        name: "#{first_name} #{last_name}"
      },
      credentials: {
        token: "mock_token",
        expires_at: 1.hour.from_now.to_i
      }
    )
  end

  def mock_linkedin_oauth(email: "oauth@example.com", uid: "linkedin-456", first_name: "OAuth", last_name: "User")
    OmniAuth.config.mock_auth[:linkedin] = OmniAuth::AuthHash.new(
      provider: "linkedin",
      uid: uid,
      info: {
        email: email,
        first_name: first_name,
        last_name: last_name,
        name: "#{first_name} #{last_name}"
      },
      credentials: {
        token: "mock_token",
        expires_at: 1.hour.from_now.to_i
      }
    )
  end

  def mock_oauth_failure(provider: :google_oauth2, message: "access_denied")
    OmniAuth.config.mock_auth[provider] = message.to_sym
  end
end

RSpec.configure do |config|
  config.include OmniauthHelpers, type: :request

  config.before(:each) do
    OmniAuth.config.mock_auth[:google_oauth2] = nil
    OmniAuth.config.mock_auth[:linkedin] = nil
  end
end
