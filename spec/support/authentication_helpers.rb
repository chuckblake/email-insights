# Authentication test helpers for RSpec
# Works with Rails 8 authentication generator pattern
module AuthenticationHelpers
  # For Request Specs - bypasses UI, creates session directly (FAST)
  # Pattern from: https://jeremykreutzbender.com/blog/controller-tests-with-rspec-and-rails-8-authentication
  def sign_in_as(user)
    Current.session = user.sessions.create!(
      user_agent: "RSpec Test Suite",
      ip_address: "127.0.0.1"
    )

    # Use ActionDispatch cookie jar to get properly signed cookie value
    ActionDispatch::TestRequest.create.cookie_jar.tap do |cookie_jar|
      cookie_jar.signed[:session_id] = Current.session.id
      cookies[:session_id] = cookie_jar[:session_id]
    end
  end

  def sign_out
    Current.session&.destroy
    cookies.delete(:session_id)
    Current.session = nil
  end
end

# System/Feature Test Helpers
module SystemAuthenticationHelpers
  # For System Specs - goes through actual UI (slow but realistic)
  # Use this ONLY when explicitly testing authentication/login flows
  def login_as(user, password: "password")
    visit new_session_path
    fill_in "Email", with: user.email_address
    fill_in "Password", with: password
    click_button "Sign in"

    # Wait for redirect to complete
    expect(page).to have_current_path(root_path, wait: 5)
  end

  # For System Specs - programmatic session creation (faster)
  # Use this for tests that need authentication but aren't testing the login flow
  def sign_in_as(user)
    # Create session in the database
    session = user.sessions.create!(
      user_agent: "RSpec Test Suite",
      ip_address: "127.0.0.1"
    )

    # Create a signed cookie value matching Rails' format
    # Rails uses cookies.signed.permanent[:session_id] = { value: session.id, ... }
    secret_key_base = Rails.application.secret_key_base
    key_generator = ActiveSupport::KeyGenerator.new(secret_key_base, iterations: 1000)
    secret = key_generator.generate_key("signed cookie")
    verifier = ActiveSupport::MessageVerifier.new(secret, serializer: JSON)

    # Generate the signed cookie value
    signed_value = verifier.generate(session.id)

    # Set cookie using Cuprite's cookie management
    # First visit a page to establish browser context
    visit root_path

    # Use Capybara's cookie API via Cuprite
    page.driver.set_cookie("session_id", signed_value, {
      path: "/",
      httponly: true,
      same_site: "Lax"
    })

    # Refresh to pick up the new session cookie
    visit current_path
  end

  # For System Specs - sets arbitrary session keys via the test-only backdoor.
  # Use for session-based state: anonymous tokens, feature flags, onboarding steps.
  def set_session(**keys)
    visit test_set_session_path(**keys)
  end

  def logout
    click_button "Sign out"
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers, type: :request
  config.include AuthenticationHelpers, type: :system
  config.include SystemAuthenticationHelpers, type: :system

  config.after(:each) { Current.reset }
end
