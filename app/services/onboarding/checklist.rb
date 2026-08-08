# frozen_string_literal: true

# The canonical setup spine for a new account — the single source of truth for
# what "getting started" means. The /getting_started page renders from STEPS,
# and each step's completion is computed from account data, so progress is
# always honest.
#
# CUSTOMIZE PER APP: replace these starter steps with your product's real setup
# spine as features ship. The rule (CLAUDE.md): when a feature is part of a new
# account's core setup flow, add a step here. The onboarding integrity spec
# forces every step's route and support anchor to resolve, and the guide picks
# it up automatically — so onboarding stays in step with the product instead
# of rotting.
class Onboarding::Checklist
  STEPS = [
    Onboarding::Step.new(
      key: :confirm_email,
      title: "Confirm your email",
      description: "Click the link in the confirmation email we sent you. Some features stay locked until your address is confirmed.",
      cta_label: "Open settings",
      route: :settings_general_path,
      support_anchor: "settings",
      completion: ->(account) { account.users.where.not(confirmed_at: nil).any? }
    ),
    Onboarding::Step.new(
      key: :api_key,
      title: "Generate an API key",
      description: "Agents and scripts authenticate with a bearer token. Generate one to call the API programmatically.",
      cta_label: "Create key",
      route: :settings_api_key_path,
      support_anchor: "api",
      completion: ->(account) { account.users.where.not(api_key_digest: nil).any? }
    ),
    Onboarding::Step.new(
      key: :billing,
      title: "Start your subscription",
      description: "Unlock paid features by starting a subscription. You can review plans and manage billing any time.",
      cta_label: "View billing",
      route: :settings_billing_path,
      support_anchor: "settings",
      completion: ->(account) { account.paid? }
    )
  ].freeze

  def self.for(account)
    new(account)
  end

  def initialize(account)
    @account = account
    @completion = {}
  end

  def steps
    STEPS
  end

  # Memoized per step so a single page render (progress count and the per-step
  # list) doesn't re-run the same existence queries several times over.
  def complete?(step)
    @completion.fetch(step.key) { @completion[step.key] = step.complete?(@account) }
  end

  def completed_count
    STEPS.count { |step| complete?(step) }
  end

  def total
    STEPS.size
  end

  def all_complete?
    completed_count == total
  end
end
