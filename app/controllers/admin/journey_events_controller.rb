# frozen_string_literal: true

class Admin::JourneyEventsController < Admin::BaseController
  before_action :private_cache

  def show
    @profile = JourneyProfile.find_by(id: params[:journey_profile_id])
    @event = @profile.events.email.find_by(id: params[:id]) if @profile

    render file: Rails.public_path.join("404.html"), layout: false, status: :not_found unless @event
  end

  private

  def private_cache
    response.headers["Cache-Control"] = "private, no-store"
  end
end
