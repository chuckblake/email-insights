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
  def sign_in_as(user, path: root_path)
    session = user.sessions.create!(user_agent: "RSpec Test Suite", ip_address: "127.0.0.1")
    jar = ActionDispatch::TestRequest.create.cookie_jar
    jar.signed[:session_id] = session.id
    value = Rack::Utils.escape(jar[:session_id])

    # An explicit domain lets Chromium accept the cookie before the first visit.
    # Ferrum maps httponly and samesite to the DevTools cookie options.
    options = { domain: page.server.host, path: "/", httponly: true, samesite: "Lax" }
    driver = page.driver
    if driver.respond_to?(:set_cookie)
      driver.set_cookie("session_id", value, options)
    else
      driver.browser.cookies.set(**options, name: "session_id", value: value)
    end

    page.visit(path)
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
