# frozen_string_literal: true

# == Schema Information
#
# Table name: pilot_profiles
# Database name: primary
#
#  id                   :bigint           not null, primary key
#  asked_to_continue    :boolean          default(FALSE), not null
#  data                 :jsonb            not null
#  lifecycle_lead_email :string           not null
#  paid_or_budgeted     :boolean          default(FALSE), not null
#  status               :integer          default(0), not null
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  account_id           :bigint           not null
#
# Indexes
#
#  index_pilot_profiles_on_account_id  (account_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#
class PilotProfile < ApplicationRecord
  include Datable

  data_column :data
  json_data_accessors(
    lifecycle_flows: { default: [] },
    priorities: { default: [] },
    constraints: { default: [] },
    preferred_metrics: { default: [] }
  )

  belongs_to :account
  has_many :competitor_programs, through: :account

  enum :status, { onboarding: 0, active: 1, completed: 2, withdrawn: 3 }, prefix: true

  normalizes :lifecycle_lead_email, with: -> { _1.strip.downcase }

  validates :lifecycle_lead_email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :lifecycle_flows, :priorities, :constraints, :preferred_metrics, presence: true

  def ready_for_analysis?
    valid? && competitor_programs.active.count.between?(5, 10)
  end
end
