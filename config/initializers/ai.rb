# frozen_string_literal: true

# AI platform configuration.
#
# Per-account monthly AI budget (Ai::Budget, checked before every provider
# dispatch that carries an account). The value is INTEGER MICRO-USD
# (1_000_000 = $1) — matching AiCall.cost_micro_usd, so no float money.
#
# nil / unset = unlimited (the default). Uncomment to cap spend:
#
# Rails.application.config.x.ai.monthly_budget_micro_usd = 50_000_000 # $50/account/month
#
# When the cap is reached, the client layer raises Ai::BudgetExceededError
# before dispatching to the provider, and records the blocked attempt in the
# AiCall ledger (status: failed, no cost). Spend only accrues for models with
# a configured price in Ai::Pricing.
