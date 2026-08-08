# Tag-based test metadata
#
# System specs are auto-tagged :system for selective inclusion via --tag.
# Exclusion from default runs is handled by rake task pattern (lib/tasks/spec.rake),
# not by filter_run_excluding.
#
#   rake spec               # excludes system (via exclude_pattern)
#   rake spec:all           # everything including system
#   rake spec:system        # only system specs
#   rake spec:unit          # models, jobs, mailers, channels
#   rake spec:requests      # request specs
#   bin/rspec --tag system  # only system specs via CLI
#
# LLM evals (spec/evals/) are auto-tagged :ai_eval. Unlike system specs, they
# ARE excluded via filter_run_excluding: evals call real model APIs (cost
# money, need keys) and their assertions are statistical, so they must stay
# out of EVERY default run — rake spec, rake spec:all, and bare bin/rspec
# alike, not just the default rake pattern. Run them deliberately:
#
#   RUN_AI_EVALS=1 bin/rspec spec/evals
#
# See docs/patterns/llm-evals.md.
RSpec.configure do |config|
  config.define_derived_metadata(file_path: %r{/spec/system/}) do |metadata|
    metadata[:system] = true
  end

  config.define_derived_metadata(file_path: %r{/spec/evals/}) do |metadata|
    metadata[:ai_eval] = true
  end
  config.filter_run_excluding(ai_eval: true) unless ENV["RUN_AI_EVALS"] == "1"
end
