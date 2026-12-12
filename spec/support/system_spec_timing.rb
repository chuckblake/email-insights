# System spec timing budget.
#
# Warns when system specs exceed expected duration:
#   - rack_test: 2 seconds
#   - cuprite:   5 seconds
#
# Override thresholds via environment variables:
#   SYSTEM_SPEC_BUDGET_RACK_TEST=3 bin/agent-rspec suite
#   SYSTEM_SPEC_BUDGET_CUPRITE=10  bin/agent-rspec suite
#
# Slow specs are auto-tagged :slow for filtering:
#   bin/agent-rspec run spec/system/ --tag ~slow
#
SYSTEM_SPEC_THRESHOLDS = {
  rack_test: ENV.fetch("SYSTEM_SPEC_BUDGET_RACK_TEST", 2).to_f,
  cuprite: ENV.fetch("SYSTEM_SPEC_BUDGET_CUPRITE", 5).to_f
}.freeze

RSpec.configure do |config|
  # Capybara resets the driver during teardown. Sample it while the example is still active.
  config.prepend_after(:each, type: :system) do
    @system_spec_driver = Capybara.current_driver
    @system_spec_finished = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end

  config.before(:each, type: :system) do
    @system_spec_ready = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end

  config.around(:each, type: :system) do |example|
    start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    example.run
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start

    driver = @system_spec_driver || Capybara.current_driver
    threshold = SYSTEM_SPEC_THRESHOLDS.fetch(driver, SYSTEM_SPEC_THRESHOLDS[:cuprite])

    example.metadata[:slow] = true if elapsed > threshold
    if elapsed > threshold || ENV["SYSTEM_SPEC_TIMING"] == "1"
      setup = (@system_spec_ready || start) - start
      teardown = elapsed - ((@system_spec_finished || start + elapsed) - start)
      warn "[TIMING] #{example.metadata[:full_description]} " \
           "took %.2fs (budget: %.1fs for %s) setup=%.3fs example=%.3fs teardown=%.3fs" %
             [elapsed, threshold, driver, setup, elapsed - setup - teardown, teardown]
    end
  end
end
