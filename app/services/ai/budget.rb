# frozen_string_literal: true

# Per-account monthly AI spend guard. Checked by Ai::Instrumentation before
# each provider dispatch — only when the call carries an account (explicitly,
# or resolved from the user). Accountless calls are never budget-limited.
#
# The cap lives in config (see config/initializers/ai.rb):
#
#   Rails.application.config.x.ai.monthly_budget_micro_usd = 50_000_000 # $50
#
# nil / unset means unlimited. Spend is the sum of AiCall.cost_micro_usd for
# the account in the current calendar month; rows with unknown cost sum as
# zero, so unpriced models don't consume budget.
class Ai::Budget
  def self.check!(account)
    return if account.nil?

    limit = monthly_budget_micro_usd
    return if limit.nil?

    spent = AiCall.for_account(account).current_month.sum(:cost_micro_usd)
    return if spent < limit

    raise Ai::BudgetExceededError,
      "AI budget exceeded for account #{account.id}: " \
      "spent $#{format('%.2f', spent / 1_000_000.0)} of " \
      "$#{format('%.2f', limit / 1_000_000.0)} this month"
  end

  def self.monthly_budget_micro_usd
    Rails.application.config.x.ai.monthly_budget_micro_usd
  end
end
