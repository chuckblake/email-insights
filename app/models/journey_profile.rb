# frozen_string_literal: true

class JourneyProfile < ApplicationRecord
  MAX_ADDRESS_DRAWS = 100
  ADDRESS_INDEXES = %w[index_journey_address_reservations_on_address_digest index_journey_profiles_on_address_digest].freeze

  belongs_to :journey_report, inverse_of: :profiles
  has_many :events, class_name: "JourneyEvent", dependent: :destroy, inverse_of: :journey_profile

  validates :label, presence: true, uniqueness: { scope: :journey_report_id }, length: { maximum: 40 }
  validate do
    errors.add(:label, "must be a public label") unless Journeys::Redactor.safe?(label)
  end

  def self.digest(address)
    Digest::SHA256.hexdigest(address.strip.downcase)
  end

  # Two different list words in random order, so 3,998,000 pairs; no suffix.
  def self.draw_address(domain)
    first, second = Journeys::AddressWords::WORDS.sample(2, random: SecureRandom)
    "#{first}-#{second}@#{domain}"
  end

  # Only the provisioning response contains the full address. Every issued
  # address keeps a permanent reservation, so it is never assigned again.
  def self.provision!(report, label)
    domain = ENV["JOURNEY_INBOUND_DOMAIN"].to_s.strip.downcase
    raise JourneyReport::Conflict, "Set JOURNEY_INBOUND_DOMAIN" unless domain.match?(/\A[a-z0-9.-]+\.[a-z]{2,}\z/)

    report.with_lock do
      raise JourneyReport::Conflict, "Reopen the issue first" unless report.collecting?
      new(journey_report_id: report.id, label: label).validate!

      allocate_address(report, label, domain)
    end
  end

  # Named so it never shadows Class#allocate, which Active Record uses to load records.
  def self.allocate_address(report, label, domain)
    MAX_ADDRESS_DRAWS.times do
      address = draw_address(domain)
      profile = reserve(report, label, address)
      return [ profile, address ] if profile
    end
    raise JourneyReport::Conflict, "Could not allocate a tracking address. Try again."
  end
  private_class_method :allocate_address

  # Returns nil when the address is already reserved or held by a live profile.
  # The savepoint discards this attempt's reservation; any other error propagates.
  def self.reserve(report, label, address)
    transaction(requires_new: true) do
      JourneyAddressReservation.create!(address_digest: digest(address))
      report.profiles.create!(label: label, address_digest: digest(address))
    end
  rescue ActiveRecord::RecordNotUnique => error
    raise unless ADDRESS_INDEXES.include?(error.cause.try(:result)&.error_field(PG::PG_DIAG_CONSTRAINT_NAME))
  end
  private_class_method :reserve
end
