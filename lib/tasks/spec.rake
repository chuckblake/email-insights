# frozen_string_literal: true

return unless defined?(RSpec)

require "rspec/core/rake_task"

# Override default `rake spec` to exclude system specs (they require Cuprite/headless Chrome).
# rspec-rails auto-generates per-directory tasks: spec:models, spec:jobs, spec:requests,
# spec:system, etc. — we only define what those don't cover.
RSpec::Core::RakeTask.new(:spec) do |t|
  t.exclude_pattern = "spec/system/**/*_spec.rb"
end

namespace :spec do
  desc "Unit specs: models, jobs, mailers, channels (fast)"
  RSpec::Core::RakeTask.new(:unit) do |t|
    t.pattern = "spec/models/**/*_spec.rb,spec/jobs/**/*_spec.rb,spec/mailers/**/*_spec.rb,spec/channels/**/*_spec.rb"
  end

  desc "All specs including system specs"
  RSpec::Core::RakeTask.new(:all)

  desc "Run specs in parallel across CPU cores"
  task :parallel do
    if system("bundle exec parallel_rspec --version > /dev/null 2>&1")
      system("bundle exec rake parallel:setup") || abort("Failed to setup parallel databases")
      system("bundle exec parallel_rspec --profile 5") || exit($?.exitstatus)
    else
      abort "parallel_tests not available. Run: bundle install"
    end
  end
end
