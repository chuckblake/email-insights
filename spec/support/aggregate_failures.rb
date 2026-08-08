# Enable aggregate_failures globally.
#
# Every example reports ALL assertion failures, not just the first.
# This eliminates the need for per-example :aggregate_failures tags.
#
# To disable for a specific example:
#   it "...", aggregate_failures: false do
#
RSpec.configure do |config|
  config.define_derived_metadata do |metadata|
    metadata[:aggregate_failures] = true unless metadata.key?(:aggregate_failures)
  end
end
