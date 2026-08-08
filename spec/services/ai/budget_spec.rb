# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::Budget do
  fixtures :accounts

  let(:account) { accounts(:default_account) }

  def create_call(cost:, account: self.account, created_at: Time.current)
    AiCall.create!(
      account: account,
      provider: "ruby_llm",
      model: "claude-haiku-4-5",
      purpose: "test",
      cost_micro_usd: cost,
      status: :succeeded,
      created_at: created_at
    )
  end

  def with_budget(limit)
    original = Rails.application.config.x.ai.monthly_budget_micro_usd
    Rails.application.config.x.ai.monthly_budget_micro_usd = limit
    yield
  ensure
    Rails.application.config.x.ai.monthly_budget_micro_usd = original
  end

  describe ".check!" do
    it "no-ops when no budget is configured (nil = unlimited)" do
      create_call(cost: 999_000_000)

      with_budget(nil) do
        expect { described_class.check!(account) }.not_to raise_error
      end
    end

    it "no-ops for a nil account even when a budget is set" do
      with_budget(1) do
        expect { described_class.check!(nil) }.not_to raise_error
      end
    end

    it "passes while spend is under the limit" do
      create_call(cost: 400_000)

      with_budget(1_000_000) do
        expect { described_class.check!(account) }.not_to raise_error
      end
    end

    it "raises Ai::BudgetExceededError when spend reaches the limit" do
      create_call(cost: 600_000)
      create_call(cost: 400_000)

      with_budget(1_000_000) do
        expect { described_class.check!(account) }
          .to raise_error(Ai::BudgetExceededError, /\$1\.00 of \$1\.00/)
      end
    end

    it "counts only the current calendar month" do
      create_call(cost: 5_000_000, created_at: 2.months.ago)

      with_budget(1_000_000) do
        expect { described_class.check!(account) }.not_to raise_error
      end
    end

    it "counts only the given account's spend" do
      create_call(cost: 5_000_000, account: accounts(:other_account))

      with_budget(1_000_000) do
        expect { described_class.check!(account) }.not_to raise_error
      end
    end

    it "treats unknown-cost rows as zero spend" do
      create_call(cost: nil)

      with_budget(1_000_000) do
        expect { described_class.check!(account) }.not_to raise_error
      end
    end
  end
end
