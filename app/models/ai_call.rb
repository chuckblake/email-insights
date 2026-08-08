# frozen_string_literal: true

# Ledger of every AI provider call — success and failure alike. Rows are
# written by Ai::Instrumentation (wrapped around each Ai::Clients adapter),
# and read by Ai::Budget for per-account monthly spend caps.
#
# Costs are integer micro-USD (1_000_000 = $1) to avoid float money.
# Token counts and costs are null when the provider response carried no usage
# data or the model has no configured price — never estimated.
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
class AiCall < ApplicationRecord
  belongs_to :account, optional: true
  belongs_to :user, optional: true

  enum :status, { succeeded: 0, failed: 1 }

  validates :provider, presence: true
  validates :model, presence: true
  validates :purpose, presence: true

  scope :for_account, ->(account) { where(account: account) }
  # Monthly-spend window used by Ai::Budget — current calendar month.
  scope :current_month, -> { where(created_at: Time.current.all_month) }

  # Total cost of the current scope in USD (nil-cost rows count as zero).
  #   AiCall.for_account(account).current_month.total_cost_usd
  def self.total_cost_usd
    sum(:cost_micro_usd) / 1_000_000.0
  end

  def cost_usd
    return nil if cost_micro_usd.nil?

    cost_micro_usd / 1_000_000.0
  end
end
