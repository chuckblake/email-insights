# frozen_string_literal: true

class JourneyReport < ApplicationRecord
  class Conflict < StandardError; end

  ZONE = "America/New_York"
  belongs_to :account
  has_many :profiles, class_name: "JourneyProfile", dependent: :destroy, inverse_of: :journey_report
  has_many :events, through: :profiles

  enum :status, %w[collecting generating failed draft approved published withdrawn].index_by(&:itself), validate: true
  validates :brand, presence: true, length: { maximum: 60 }
  validates :slug, presence: true, uniqueness: true, exclusion: { in: %w[summit-supply] }
  validates :week_of, presence: true, uniqueness: { conditions: -> { where.not(status: "withdrawn").or(where.not(published_at: nil)) } }, unless: :withdrawn?
  validate do
    errors.add(:week_of, "must be a Monday") unless week_of&.monday?
    errors.add(:brand, "must be a public name") unless Journeys::Redactor.safe?(brand)
  end

  def self.readable_by?(user)
    user.present? && (ENV["JOURNEYS_PAID_ONLY"] != "true" || user.staff? || user.account.paid?)
  end

  def self.current_week
    Time.current.in_time_zone(ZONE).to_date.beginning_of_week(:monday)
  end

  def release_at
    week_of.in_time_zone(ZONE).change(hour: 9)
  end

  def example? = false

  def timeline
    events.includes(:journey_profile).where(id: edition.fetch("event_ids")).order(:occurred_at, :id).to_a
  end

  def generate!
    with_lock do
      raise Conflict, "Reopen the issue first" unless collecting? || failed? || draft?
      raise Conflict, "Capture at least one email first" unless events.email.exists?

      update!(status: :generating)
      JourneyEditionJob.perform_later(id)
    end
  end

  def approve!
    with_lock do
      raise Conflict, "Generate a draft first" unless draft?
      raise Conflict, "Evidence changed. Regenerate first." unless edition["event_ids"].sort == events.ids.sort
      raise Conflict, "Screenshots are pending" if events.email.where.missing(:frame).exists?

      update!(status: :approved)
    end
  end

  def release!
    with_lock do
      return if published?
      raise Conflict, "Review and approve this issue first" unless approved?
      raise Conflict, "Outside the release week" unless week_of == self.class.current_week && release_at <= Time.current

      update!(status: :published, published_at: Time.current)
    end
  end

  def reopen!
    with_lock do
      raise Conflict, "This issue cannot be reopened" if published? || withdrawn?
      raise Conflict, "Generation in progress" if generating? && updated_at > 30.minutes.ago

      update!(status: :collecting, edition: {})
    end
  end

  def withdraw!
    with_lock { update!(status: :withdrawn) }
  end
end
