# frozen_string_literal: true

class JourneyProfile < ApplicationRecord
  belongs_to :journey_report, inverse_of: :profiles
  has_many :events, class_name: "JourneyEvent", dependent: :destroy, inverse_of: :journey_profile

  validates :label, presence: true, uniqueness: { scope: :journey_report_id }, length: { maximum: 40 }
  validate do
    errors.add(:label, "must be a public label") unless Journeys::Redactor.safe?(label)
  end

  def self.digest(address)
    Digest::SHA256.hexdigest(address.strip.downcase)
  end

  # Only the provisioning response contains the full address.
  def self.provision!(report, label)
    domain = ENV["JOURNEY_INBOUND_DOMAIN"].to_s.strip.downcase
    raise JourneyReport::Conflict, "Set JOURNEY_INBOUND_DOMAIN" unless domain.match?(/\A[a-z0-9.-]+\.[a-z]{2,}\z/)

    address = "ei-#{SecureRandom.hex(16)}@#{domain}"
    report.with_lock do
      raise JourneyReport::Conflict, "Reopen the issue first" unless report.collecting?
      profile = report.profiles.create!(label: label, address_digest: digest(address))
      [profile, address]
    end
  end
end
