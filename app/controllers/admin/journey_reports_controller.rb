# frozen_string_literal: true

class Admin::JourneyReportsController < Admin::BaseController
  def index
    now = Time.current
    @reports_count = JourneyReport.count
    @profiles_count = JourneyProfile.count
    @recent_emails_count = JourneyEvent.email.where(occurred_at: (now - 168.hours)..now).count
    @reports = reports_by_activity.page(params[:page]).per(20)
  end

  private

  def reports_by_activity
    # Count profiles separately so multiple emails never multiply a report's addresses.
    profiles = JourneyProfile.where("journey_profiles.journey_report_id = journey_reports.id")
    emails = JourneyEvent.email.joins(:journey_profile).merge(profiles)
    newest_email = emails.select("MAX(journey_events.occurred_at)").arel

    # PostgreSQL needs the subquery itself inside COALESCE, since the alias is only available on its own.
    activity = Arel.sql("COALESCE((?), journey_reports.created_at) DESC", newest_email.ast)

    JourneyReport.includes(:account)
      .select(:id, :account_id, :brand, :created_at,
        profiles.select("COUNT(*)").arel.as("profiles_count"),
        emails.select("COUNT(*)").arel.as("emails_count"),
        newest_email.as("newest_email_at"))
      .order(activity, id: :desc)
  end
end
