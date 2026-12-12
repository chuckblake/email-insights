# frozen_string_literal: true

# A permanent, digest-only record of every issued tracking address. Rows have
# no owner and outlive their profile and report.
class JourneyAddressReservation < ApplicationRecord
  validates :address_digest, presence: true
end
