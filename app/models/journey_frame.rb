# frozen_string_literal: true

class JourneyFrame < ApplicationRecord
  belongs_to :journey_event
end
