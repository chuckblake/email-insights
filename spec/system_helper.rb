require "rails_helper"

require "capybara/rspec"
require "capybara/cuprite"

Capybara.default_max_wait_time = 5
Capybara.disable_animation = true

# Build Tailwind CSS before system specs so assets are available
RSpec.configure do |config|
  config.before(:suite) do
    builds_dir = Rails.root.join("app/assets/builds")
    unless builds_dir.glob("tailwind.css").any? && builds_dir.glob("admin.css").any?
      quiet = ">/dev/null 2>&1"
      system("bin/rails tailwindcss:build #{quiet}", exception: true, chdir: Rails.root.to_s)
      system("bundle exec tailwindcss -i ./app/assets/tailwind/admin.css -o ./app/assets/builds/admin.css #{quiet}", exception: true, chdir: Rails.root.to_s)
    end
  end

  config.before(:each, type: :system) do |example|
    next driven_by(:rack_test) if example.metadata[:driver] == :rack_test

    driven_by(:cuprite, screen_size: [1440, 1210], options: {
      js_errors: true,
      headless: %w[0 false].exclude?(ENV["HEADLESS"]),
      slowmo: ENV["SLOWMO"]&.to_f,
      process_timeout: 15,
      timeout: 10,
      browser_options: ENV["DOCKER"] ? {"no-sandbox" => nil} : {}
    })

    # Use async Action Cable adapter so Turbo Stream broadcasts from
    # background jobs reach the browser via WebSocket (the default :test
    # adapter swallows broadcasts).
    ActionCable.server.config.cable = { "adapter" => "async" }
  end

  config.filter_gems_from_backtrace("capybara", "cuprite", "ferrum")
end
