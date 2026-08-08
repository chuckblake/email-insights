# frozen_string_literal: true

module Admin
  class PilotProfilesController < BaseController
    LIFECYCLE_FIELDS = %i[lifecycle_flows priorities constraints preferred_metrics].freeze

    before_action :set_pilot_profile, only: [:show, :edit, :update]

    def index
      @pilot_profiles = PilotProfile.includes(:account).order("accounts.name")
    end

    def show
      @competitor_programs = @pilot_profile.account.competitor_programs.order(active: :desc, name: :asc)
      @evidence_items = @pilot_profile.account.evidence_items
        .includes(:competitor_program)
        .order(captured_at: :desc)
        .limit(20)
    end

    def edit
      @competitor_programs = @pilot_profile.account.competitor_programs.order(:name)
    end

    def update
      PilotProfile.transaction do
        @pilot_profile.update!(profile_attributes)
        update_competitor_programs!
      end

      redirect_to admin_pilot_profile_path(@pilot_profile), notice: "Pilot profile updated."
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotFound => error
      @pilot_profile.errors.add(:base, error.message) if @pilot_profile.errors.empty?
      @competitor_programs = @pilot_profile.account.competitor_programs.order(:name)
      render :edit, status: :unprocessable_content
    end

    private

    def set_pilot_profile
      @pilot_profile = PilotProfile.includes(:account).find(params[:id])
    end

    def profile_attributes
      permitted = params.require(:pilot_profile).permit(
        :lifecycle_lead_email,
        :status,
        :paid_or_budgeted,
        :asked_to_continue,
        *LIFECYCLE_FIELDS.map { |field| "#{field}_text" }
      )

      attributes = permitted.slice(
        :lifecycle_lead_email,
        :status,
        :paid_or_budgeted,
        :asked_to_continue
      )
      LIFECYCLE_FIELDS.each do |field|
        text_key = "#{field}_text"
        attributes[field] = normalize_lines(permitted[text_key]) if permitted.key?(text_key)
      end
      attributes
    end

    def competitor_program_params
      params.require(:pilot_profile).permit(competitor_programs: [:id, :name, :active, :source_notes])
        .fetch(:competitor_programs, {})
        .values
    end

    def update_competitor_programs!
      competitor_program_params.each do |attributes|
        id = attributes.delete(:id)
        next if id.blank? && attributes[:name].blank?

        program = id.present? ? @pilot_profile.account.competitor_programs.find(id) :
          @pilot_profile.account.competitor_programs.new
        program.update!(attributes)
      end
    end

    def normalize_lines(value)
      value.to_s.lines.map(&:strip).reject(&:blank?).uniq
    end
  end
end
