# frozen_string_literal: true

# Helpers for fixture-based LLM evals. See docs/patterns/llm-evals.md.
#
# Eval specs are auto-tagged :ai_eval (spec/support/tag_exclusions.rb) and
# excluded from every default run. Run them deliberately:
#
#   RUN_AI_EVALS=1 bin/rspec spec/evals
#
# This file is NOT in spec/support (which is auto-required for all runs) —
# eval specs require it explicitly via require_relative.
module EvalHelper
  FIXTURES_DIR = Pathname.new(File.expand_path("fixtures", __dir__))

  # Loads every YAML fixture under spec/evals/fixtures/<subdir>/, each merged
  # with its "fixture_name" for cassette naming and failure messages.
  def eval_fixtures(subdir)
    Dir.glob(FIXTURES_DIR.join(subdir.to_s, "*.yml")).sort.map do |path|
      YAML.load_file(path).merge("fixture_name" => File.basename(path, ".yml"))
    end
  end

  def word_count(text)
    text.to_s.scan(/[\w'-]+/).length
  end

  # Same skip contract as spec/services/ai/integration_spec.rb — evals stay
  # green when API keys are missing or placeholders.
  def skip_without_key(key_path)
    value = Rails.application.credentials.dig(*key_path)
    skip "#{key_path.join('.')} not configured in test credentials" if value.blank? || value.to_s.start_with?("test-")
  end
end

RSpec.configure do |config|
  config.include EvalHelper, ai_eval: true
end
