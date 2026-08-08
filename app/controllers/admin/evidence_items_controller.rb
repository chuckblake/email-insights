# frozen_string_literal: true

module Admin
  class EvidenceItemsController < BaseController
    before_action :set_pilot_profile
    before_action :set_evidence_item, only: [:edit, :update, :destroy]

    def index
      @evidence_items = evidence_scope.includes(:competitor_program).order(captured_at: :desc)
    end

    def new
      @evidence_item = evidence_scope.new(captured_at: Time.current)
    end

    def create
      @evidence_item = evidence_scope.new(evidence_attributes)
      assign_competitor_program

      if permitted_collection_method? && @evidence_item.save
        redirect_to admin_pilot_profile_path(@pilot_profile), notice: "Evidence recorded."
      else
        add_collection_method_error unless permitted_collection_method?
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      @evidence_item.assign_attributes(evidence_attributes)
      assign_competitor_program if evidence_params[:competitor_program_id].present?

      if permitted_collection_method? && @evidence_item.save
        redirect_to admin_pilot_profile_path(@pilot_profile), notice: "Evidence updated."
      else
        add_collection_method_error unless permitted_collection_method?
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @evidence_item.destroy!
      redirect_to admin_pilot_profile_path(@pilot_profile), notice: "Evidence removed."
    end

    private

    def set_pilot_profile
      @pilot_profile = PilotProfile.includes(:account).find(params[:pilot_profile_id])
    end

    def set_evidence_item
      @evidence_item = evidence_scope.find(params[:id])
    end

    def evidence_scope
      @pilot_profile.account.evidence_items
    end

    def evidence_params
      params.require(:evidence_item).permit(
        :competitor_program_id,
        :source_url,
        :comparison_url,
        :captured_at,
        :observation,
        :collection_method,
        :retained_until
      )
    end

    def evidence_attributes
      evidence_params.except(:competitor_program_id, :collection_method).tap do |attributes|
        if evidence_params[:collection_method].present? && permitted_collection_method?
          attributes[:collection_method] = evidence_params[:collection_method]
        end
      end
    end

    def assign_competitor_program
      @evidence_item.competitor_program = @pilot_profile.account.competitor_programs.find(
        evidence_params[:competitor_program_id]
      )
    rescue ActiveRecord::RecordNotFound
      @evidence_item.errors.add(:competitor_program, "must belong to the pilot account")
    end

    def permitted_collection_method?
      method = evidence_params[:collection_method]
      method.blank? || EvidenceItem.collection_methods.key?(method)
    end

    def add_collection_method_error
      @evidence_item.errors.add(:collection_method, "is not a permitted collection method")
    end
  end
end
