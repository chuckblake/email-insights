# frozen_string_literal: true

class ReportsController < ApplicationController
  layout "publication"
  allow_unauthenticated_access
  before_action :private_cache
  before_action :set_report, except: :index

  def index
    @reports = JourneyReport.published.order(published_at: :desc).to_a
    @sample = Journeys::Example.new
    @reports << @sample
    @beta_signup = BetaSignup.new
  end

  def show
    @member = JourneyReport.readable_by?(current_user)
    session[:return_to_url] = report_path(@report.slug) unless logged_in?
    @events = @report.timeline
    @profiles = @report.profiles.to_a.sort_by(&:label)
    @messages = @events.select(&:email?)
    @dates = @events.map { |event| event.occurred_at.in_time_zone(JourneyReport::ZONE).to_date }
    @days = (@dates.min..@dates.max)
    @day_count = (@days.last - @days.first).to_i + 1
  end

  def image
    return head :unauthorized unless JourneyReport.readable_by?(current_user)
    return head :not_found if @report.example?

    event = @report.events.email.where(id: @report.edition.fetch("event_ids")).find(params[:event_id])
    frame = event.frame
    return head :not_found unless frame

    send_data(params[:size] == "thumb" ? frame.thumbnail : frame.screenshot,
      type: "image/jpeg", disposition: "inline")
  end

  private

  def set_report
    @report = if params[:slug] == "summit-supply"
      Journeys::Example.new
    else
      JourneyReport.published.find_by!(slug: params[:slug])
    end
  end

  def private_cache
    response.headers["Cache-Control"] = "private, no-store"
  end
end
