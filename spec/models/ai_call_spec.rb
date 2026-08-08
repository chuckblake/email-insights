# frozen_string_literal: true

require "rails_helper"

# == Schema Information
#
# Table name: ai_calls
# Database name: primary
#
#  id             :bigint           not null, primary key
#  cost_micro_usd :bigint
#  error_class    :string
#  input_tokens   :integer
#  latency_ms     :integer
#  metadata       :jsonb            not null
#  model          :string           not null
#  output_tokens  :integer
#  provider       :string           not null
#  purpose        :string           not null
#  status         :integer          default(0), not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  account_id     :bigint
#  user_id        :bigint
#
# Indexes
#
#  index_ai_calls_on_account_id_and_created_at  (account_id,created_at)
#  index_ai_calls_on_purpose                    (purpose)
#  index_ai_calls_on_user_id                    (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#  fk_rails_...  (user_id => users.id)
#
RSpec.describe AiCall, type: :model do
  fixtures :accounts, :users

  let(:account) { accounts(:default_account) }

  def create_call(**attrs)
    AiCall.create!(
      {
        provider: "ruby_llm",
        model: "claude-haiku-4-5",
        purpose: "test",
        status: :succeeded
      }.merge(attrs)
    )
  end

  describe "validations" do
    it "requires provider, model, and purpose" do
      call = AiCall.new
      expect(call).not_to be_valid
      expect(call.errors[:provider]).to be_present
      expect(call.errors[:model]).to be_present
      expect(call.errors[:purpose]).to be_present
    end

    it "allows accountless and userless calls" do
      expect(create_call(account: nil, user: nil)).to be_persisted
    end
  end

  describe "status enum" do
    it "defaults to succeeded" do
      call = AiCall.create!(provider: "ruby_llm", model: "claude-haiku-4-5", purpose: "test")
      expect(call).to be_succeeded
    end

    it "supports failed with an error class" do
      call = create_call(status: :failed, error_class: "Ai::TimeoutError")
      expect(call).to be_failed
      expect(AiCall.failed).to include(call)
    end
  end

  describe ".current_month" do
    it "includes only calls from the current calendar month" do
      old = create_call(created_at: 2.months.ago)
      current = create_call

      expect(AiCall.current_month).to include(current)
      expect(AiCall.current_month).not_to include(old)
    end
  end

  describe ".for_account" do
    it "scopes to the given account" do
      mine = create_call(account: account)
      other = create_call(account: accounts(:other_account))

      expect(AiCall.for_account(account)).to include(mine)
      expect(AiCall.for_account(account)).not_to include(other)
    end
  end

  describe ".total_cost_usd" do
    it "sums cost in USD over the current scope, treating null costs as zero" do
      create_call(account: account, cost_micro_usd: 1_500_000)
      create_call(account: account, cost_micro_usd: 250_000)
      create_call(account: account, cost_micro_usd: nil)

      expect(AiCall.for_account(account).total_cost_usd).to eq(1.75)
    end
  end

  describe "#cost_usd" do
    it "converts micro-USD to USD" do
      expect(create_call(cost_micro_usd: 2_000_000).cost_usd).to eq(2.0)
    end

    it "is nil when cost is unknown" do
      expect(create_call(cost_micro_usd: nil).cost_usd).to be_nil
    end
  end
end
