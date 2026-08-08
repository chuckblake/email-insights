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
  config.around(:each, type: :system) do |example|
    start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    example.run
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start

    driver = Capybara.current_driver
    threshold = SYSTEM_SPEC_THRESHOLDS.fetch(driver, SYSTEM_SPEC_THRESHOLDS[:cuprite])

    if elapsed > threshold
      example.metadata[:slow] = true
      warn "[TIMING] #{example.metadata[:full_description]} " \
           "took %.2fs (budget: %.1fs for %s)" % [elapsed, threshold, driver]
    end
  end
end
