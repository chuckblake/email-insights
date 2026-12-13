# frozen_string_literal: true

class Api::V1::JourneysController < Api::V1::BaseController
  before_action :require_staff
  before_action :load_report, except: [:index, :create]
  rescue_from ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique, Journeys::Edition::Invalid,
    ActionController::ParameterMissing, Date::Error, ArgumentError do
    render_error(message: "Check the issue date, public labels, evidence and required fields.", status: :unprocessable_content)
  end
  rescue_from JourneyReport::Conflict do |error|
    render_error(message: error.message, status: :conflict)
  end

  def index
    render_ok(result: reports.order(week_of: :desc).map { |report| summary(report) })
  end

  def create
    date = Date.iso8601(params.require(:week_of).to_s)
    brand = params.require(:brand).to_s.squish
    @report = reports.create!(brand: brand, week_of: date, slug: "#{brand.parameterize}-#{date}-#{SecureRandom.hex(3)}")
    show
  end

  def show
    response.headers["Cache-Control"] = "private, no-store"
    frames = @report.events.email.joins(:frame).ids.to_set
    render_ok(result: summary(@report).merge(
      profiles: @report.profiles.order(:id).as_json(only: [:id, :label]),
      events: @report.events.order(:occurred_at, :id).map do |event|
        row = event.slice(:id, :journey_profile_id, :kind, :subject, :body, :occurred_at)
        row[:screenshot] = image_api_v1_journey_path(@report, event_id: event.id) if frames.include?(event.id)
        row
      end,
      edition: @report.edition
    ))
  end

  def update
    @report.with_lock do
      raise JourneyReport::Conflict, "Reopen or withdraw before editing" unless @report.collecting? || @report.draft?
      @report.week_of = Date.iso8601(params.require(:week_of).to_s) if params.key?(:week_of)
      if params.key?(:edition)
        raise JourneyReport::Conflict, "Generate a draft first" unless @report.draft?
        copy = params.require(:edition).permit(:title, :intro, findings: [:heading, :text, sources: []])
        @report.edition = Journeys::Edition.validate(copy.to_h, @report.edition.fetch("event_ids"))
      end
      @report.save!
    end
    show
  end

  def profile
    profile, address = JourneyProfile.provision!(@report, params.require(:label).to_s.squish)
    response.headers["Cache-Control"] = "private, no-store"
    render_ok(result: { id: profile.id, label: profile.label, address: address })
  end

  def event
    raise ArgumentError unless (JourneyEvent.kinds.keys - ["email"]).include?(params.require(:kind))
    @report.with_lock do
      raise JourneyReport::Conflict, "Reopen before adding observations" unless @report.collecting?
      profile = @report.profiles.find(params.require(:profile_id))
      event = profile.events.create!(
        kind: params[:kind], subject: Journeys::Redactor.clean(params.require(:subject)),
        body: Journeys::Redactor.clip(Journeys::Redactor.clean(params[:body]), 5_000),
        occurred_at: Time.iso8601(params.require(:occurred_at).to_s)
      )
      render_ok(result: { id: event.id })
    end
  end

  def image
    frame = @report.events.email.find(params[:event_id]).frame
    raise ActiveRecord::RecordNotFound unless frame
    response.headers["Cache-Control"] = "private, no-store"
    send_data frame.screenshot, type: "image/jpeg", disposition: "inline"
  end

  def transition
    case params.require(:operation)
    when "generate" then @report.generate!
    when "approve" then @report.approve!
    when "publish" then @report.release!
    when "withdraw" then @report.withdraw!
    when "reopen" then @report.reopen!
    when "render" then @report.events.email.where.missing(:frame).find_each(&:queue_screenshot)
    else raise ArgumentError
    end
    render_ok(result: summary(@report.reload))
  end

  private

  def reports = current_user.account.journey_reports

  def load_report
    @report = reports.find(params[:id])
  end

  def require_staff
    render_error(message: "Staff API key required.", status: :forbidden) unless current_user.staff?
  end

  def summary(report)
    report.slice(:id, :brand, :slug, :week_of, :status, :published_at).merge(release_at: report.release_at)
  end
end
