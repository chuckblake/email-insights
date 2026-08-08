# frozen_string_literal: true

# == Schema Information
#
# Table name: payments
# Database name: primary
#
#  id                         :bigint           not null, primary key
#  access_ends_at             :datetime
#  access_months              :integer          not null
#  access_starts_at           :datetime
#  amount_cents               :integer          not null
#  currency                   :string           default("usd")
#  refunded_at                :datetime
#  status                     :string           default("pending"), not null
#  created_at                 :datetime         not null
#  updated_at                 :datetime         not null
#  account_id                 :bigint           not null
#  payer_id                   :bigint           not null
#  stripe_checkout_session_id :string
#  stripe_payment_intent_id   :string
#
# Indexes
#
#  index_payments_on_account_id                  (account_id)
#  index_payments_on_account_id_and_status       (account_id,status)
#  index_payments_on_payer_id                    (payer_id)
#  index_payments_on_stripe_checkout_session_id  (stripe_checkout_session_id) UNIQUE
#  index_payments_on_stripe_payment_intent_id    (stripe_payment_intent_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#  fk_rails_...  (payer_id => users.id)
#
class Payment < ApplicationRecord
  # CUSTOMIZE PER APP: Set your pricing and access duration
  PRICE_CENTS = 0 # e.g. 999 = $9.99, 3999 = $39.99
  ACCESS_MONTHS = 1
  REFUND_WINDOW_DAYS = 7

  # Associations
  belongs_to :account
  belongs_to :payer, class_name: "User"

  # Enums
  enum :status, { pending: "pending", completed: "completed", refunded: "refunded" }

  # Validations
  validates :amount_cents, presence: true
  validates :access_months, presence: true

  # Scopes
  scope :successful, -> { where(status: :completed) }

  def refundable?
    return false unless completed?
    return false if access_starts_at.nil?

    access_starts_at > REFUND_WINDOW_DAYS.days.ago
  end

  def activate!
    return unless completed?

    start_time = Time.current
    end_time = if account.subscription_expires_at&.future?
      account.subscription_expires_at + access_months.months
    else
      start_time + access_months.months
    end

    update!(
      access_starts_at: start_time,
      access_ends_at: end_time
    )

    account.update!(subscription_expires_at: end_time)
  end

  def process_refund!
    return false unless refundable?

    update!(
      status: :refunded,
      refunded_at: Time.current
    )

    # Revoke access if this was the only payment providing access
    if account.payments.successful.where.not(id: id).none?
      account.update!(subscription_expires_at: nil)
    end

    true
  end
end
