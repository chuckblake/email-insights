# frozen_string_literal: true

# Wraps every Ai::Clients adapter #ask with:
#
#   1. The per-account budget guard (Ai::Budget.check!) before dispatch.
#   2. Latency measurement.
#   3. An AiCall ledger row on BOTH the success and failure path.
#
# Adapters `prepend Ai::Instrumentation` so this runs around their own
# error-mapping rescues — failure rows record the mapped Ai::* error class.
# Budget-blocked calls are also recorded (status failed,
# error_class Ai::BudgetExceededError, no cost) so blocked demand is visible.
#
# Adapters report provider usage by calling `capture_ai_usage` once the
# response object is in hand. When a provider response lacks usage data the
# tokens stay nil — recorded as nulls, never estimated.
#
# Ledger writes are non-fatal by design: a failure to write an AiCall row must
# never break (or fail) the AI call itself — it is rescued and logged.
module Ai::Instrumentation
  def ask(*args, **kwargs, &block)
    @ai_usage = nil
    started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    Ai::Budget.check!(ai_ledger_account)

    result = super
    record_ai_call(status: :succeeded, started_at: started_at)
    result
  rescue => error
    record_ai_call(status: :failed, started_at: started_at, error: error)
    raise
  end

  private

  # Called by adapters with tokens extracted from the provider response.
  def capture_ai_usage(input_tokens:, output_tokens:)
    @ai_usage = { input_tokens: input_tokens, output_tokens: output_tokens }
  end

  def record_ai_call(status:, started_at:, error: nil)
    usage = @ai_usage || {}
    model = prompt.model.presence || "unknown"

    AiCall.create!(
      account: ai_ledger_account,
      user: ai_ledger_user,
      provider: ai_provider_name,
      model: model,
      purpose: ai_ledger_purpose,
      input_tokens: usage[:input_tokens],
      output_tokens: usage[:output_tokens],
      latency_ms: elapsed_ms(started_at),
      cost_micro_usd: Ai::Pricing.cost_micro_usd(
        model: model,
        input_tokens: usage[:input_tokens],
        output_tokens: usage[:output_tokens]
      ),
      status: status,
      error_class: error&.class&.name
    )
  rescue => e
    # Non-fatal: the ledger must never break the AI call.
    Rails.logger.error "[Ai::Instrumentation] ledger write failed: #{e.class}: #{e.message}"
    nil
  end

  # Adapters may override with an explicit name. The default derives from the
  # class name, guarding against acronym inflections (the ruby_llm gem
  # registers "RubyLLM" as an acronym, which would yield "rubyllm").
  PROVIDER_NAMES = {
    "Ai::Clients::Anthropic" => "anthropic",
    "Ai::Clients::OpenAI" => "open_ai",
    "Ai::Clients::RubyLLM" => "ruby_llm"
  }.freeze

  def ai_provider_name
    PROVIDER_NAMES.fetch(self.class.name) { self.class.name.demodulize.underscore }
  end

  def ai_ledger_account
    explicit = prompt.account if prompt.respond_to?(:account)
    explicit || ai_ledger_user&.account
  end

  def ai_ledger_user
    prompt.user if prompt.respond_to?(:user)
  end

  def ai_ledger_purpose
    purpose = prompt.purpose if prompt.respond_to?(:purpose)
    purpose.presence || "ad_hoc"
  end

  def elapsed_ms(started_at)
    ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000).round
  end
end
