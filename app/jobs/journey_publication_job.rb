# frozen_string_literal: true

class JourneyPublicationJob < ApplicationJob
  limits_concurrency to: 1, key: -> { "journey-publication" }, duration: 10.minutes

  def perform
    monday = JourneyReport.current_week
    JourneyReport.where(week_of: [monday, monday + 7.days]).find_each do |report|
      if report.approved? && Time.current >= report.release_at
        report.release!
      elsif report.collecting? && Time.current >= report.release_at - 1.day && report.events.email.exists?
        report.generate!
      end
    end
  end
end
