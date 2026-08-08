# frozen_string_literal: true

# List-price table used by Ai::Instrumentation to convert provider-reported
# token usage into ledger cost. Cost is computed only from actual usage data
# multiplied by published list prices — when either token count is missing or
# the model is not in the table, the cost is nil (never estimated).
class Ai::Pricing
  # CUSTOMIZE PER APP: prices in micro-USD per million tokens
  # (1_000_000 = $1/MTok). Current as of 2026-07 — verify against
  # https://platform.claude.com/docs/en/pricing and https://openai.com/pricing
  # when adding models.
  MODEL_PRICES = {
    "claude-haiku-4-5"  => { input: 1_000_000,  output: 5_000_000 },   # $1 / $5 per MTok
    "claude-sonnet-4-5" => { input: 3_000_000,  output: 15_000_000 },  # $3 / $15
    "claude-sonnet-4-6" => { input: 3_000_000,  output: 15_000_000 },  # $3 / $15
    "claude-sonnet-4"   => { input: 3_000_000,  output: 15_000_000 },  # $3 / $15
    "claude-opus-4-1"   => { input: 15_000_000, output: 75_000_000 },  # $15 / $75
    "gpt-4o-mini"       => { input: 150_000,    output: 600_000 },     # $0.15 / $0.60
    "gpt-4o"            => { input: 2_500_000,  output: 10_000_000 }   # $2.50 / $10
  }.freeze

  # Longest keys first so "claude-sonnet-4-5" wins over "claude-sonnet-4"
  # when prefix-matching dated model ids like "claude-sonnet-4-5-20250929".
  PREFIX_KEYS = MODEL_PRICES.keys.sort_by { |key| -key.length }.freeze

  def self.cost_micro_usd(model:, input_tokens:, output_tokens:)
    return nil unless input_tokens && output_tokens

    prices = prices_for(model)
    return nil unless prices

    ((input_tokens * prices[:input] + output_tokens * prices[:output]) / 1_000_000.0).round
  end

  def self.prices_for(model)
    return nil if model.blank?

    MODEL_PRICES[model] ||
      PREFIX_KEYS.find { |key| model.start_with?(key) }&.then { |key| MODEL_PRICES[key] }
  end
end
