# frozen_string_literal: true

class Admin::JourneyEventsController < Admin::BaseController
  before_action :private_cache

  def index
    @profile = JourneyProfile.find_by(id: params[:journey_profile_id])
    return render_not_found unless @profile

    @events = @profile.events.order(occurred_at: :desc, id: :desc).page(params[:page]).per(20)
  end

  def show
    @profile = JourneyProfile.find_by(id: params[:journey_profile_id])
    @event = @profile.events.email.find_by(id: params[:id]) if @profile

    render_not_found unless @event
  end

  private

  def render_not_found
    render file: Rails.public_path.join("404.html"), layout: false, status: :not_found
  end

  def private_cache
    response.headers["Cache-Control"] = "private, no-store"
  end
end
