require "simplecov"
SimpleCov.start do
  enable_coverage :branch

  add_group "Admin Controllers", "app/controllers/admin"
  add_group "Controllers", "app/controllers"
  add_group "Models", "app/models"
  add_group "Services", "app/services"
  add_group "Jobs", "app/jobs"
  add_group "Mailers", "app/mailers"
  add_group "Helpers", "app/helpers"
  add_group "Channels", "app/channels"

  add_filter "spec/"
  add_filter "config/"
  add_filter "db/"
  add_filter "lib/"

  # Load ignore manifest
  ignore_file = File.join(Dir.pwd, ".coverage_ignore")
  if File.exist?(ignore_file)
    File.readlines(ignore_file).each do |line|
      path = line.strip.split("#").first&.strip
      next if path.nil? || path.empty?
      add_filter path
    end
  end
end

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups
end
