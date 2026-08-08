# frozen_string_literal: true

# == Schema Information
#
# Table name: user_consents
# Database name: primary
#
#  id           :bigint           not null, primary key
#  consent_type :integer          not null
#  ip_address   :string
#  status       :integer          default(0), not null
#  url          :string
#  user_agent   :string
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  user_id      :bigint           not null
#
# Indexes
#
#  idx_user_consents_lookup        (user_id,consent_type,created_at)
#  index_user_consents_on_user_id  (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
class UserConsent < ApplicationRecord
  REGISTRATION_CONSENT_TYPES = %i[terms_of_use privacy_policy].freeze

  belongs_to :user

  enum :consent_type, { terms_of_use: 0, privacy_policy: 1 }
  enum :status, { accepted: 0, rejected: 1 }, default: :accepted

  validates :consent_type, presence: true
  validates :status, presence: true

  scope :accepted, -> { where(status: :accepted) }
  scope :for_type, ->(type) { where(consent_type: type) }
  scope :latest, -> { order(created_at: :desc) }
end
