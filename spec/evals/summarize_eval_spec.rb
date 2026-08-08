# frozen_string_literal: true

require "rails_helper"
require_relative "eval_helper"

# Structural eval for the ai/summarize repo prompt (Ai::Summarize).
#
# Evals assert STRUCTURAL properties of model output — length bounds and
# must-mention terms from the fixture — never exact matches. Excluded from
# default runs (:ai_eval); run with: RUN_AI_EVALS=1 bin/rspec spec/evals
# See docs/patterns/llm-evals.md.
RSpec.describe "Ai::Summarize eval", :ai_eval, :vcr do
  before do
    skip "AI system not installed (--skip-ai-system)" unless ai_summarize_available?
    skip_without_key([:llm, :anthropic])
  end

  def ai_summarize_available?
    Ai::Summarize
    true
  rescue NameError
    false
  end

  it "summarizes each fixture within structural bounds" do
    eval_fixtures("summarize").each do |fixture|
      VCR.use_cassette("evals/summarize/#{fixture['fixture_name']}") do
        result = Ai::Summarize.call(text: fixture["input"], max_words: fixture["max_words"])

        aggregate_failures "fixture #{fixture['fixture_name']}" do
          expect(result).to be_success

          # Length window: non-empty, and within 1.5x the requested bound
          # (models overshoot word limits slightly — a hard equality here
          # would make the eval flaky without making it more meaningful).
          expect(word_count(result.summary)).to be_between(1, (fixture["max_words"] * 1.5).ceil)

          # A faithful summary must mention the fixture's load-bearing terms.
          fixture["must_mention"].each do |term|
            expect(result.summary.downcase).to include(term.downcase),
              "expected summary to mention #{term.inspect}: #{result.summary.inspect}"
          end
        end
      end
    end
  end
end
