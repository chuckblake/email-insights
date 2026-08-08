require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module EmailInsights
  class Application < Rails::Application
    config.load_defaults 8.2
    config.autoload_lib(ignore: %w[assets tasks scripts])
    config.generators.system_tests = nil

    config.generators do |g|
      g.test_framework :rspec,
                       fixtures: true,
                       view_specs: false,
                       helper_specs: true,
                       routing_specs: false,
                       controller_specs: false,
                       request_specs: true
    end

    # Use SolidQueue in real environments; keep the default :test adapter
    # in tests so jobs collect in ActiveJob::Base.queue_adapter.enqueued_jobs
    # for assert_enqueued_with-style assertions (and so tests don't need the
    # queue DB connection).
    config.active_job.queue_adapter = :solid_queue unless Rails.env.test?
  end
end
