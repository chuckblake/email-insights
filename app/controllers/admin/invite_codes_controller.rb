# frozen_string_literal: true

module Admin
  class InviteCodesController < BaseController
    before_action :set_invite_code, only: [:show, :edit, :update, :destroy]

    def index
      sort_state = InviteCode.sort_state(params)

      @invite_codes = InviteCode.search(params[:search])
                                 .filter_by(params)
                                 .sorted_by(params)
                                 .page(params[:page]).per(20)

      @sort_column = sort_state[:column]
      @sort_direction = sort_state[:direction]
    end

    def show
    end

    def new
      @invite_code = InviteCode.new
    end

    def create
      @invite_code = InviteCode.new(invite_code_params.merge(created_by_user: Current.true_user))
      if @invite_code.save
        redirect_to admin_invite_code_path(@invite_code), notice: "Invite code created."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @invite_code.update(invite_code_params)
        redirect_to admin_invite_code_path(@invite_code), notice: "Invite code updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @invite_code.destroy
      redirect_to admin_invite_codes_path, notice: "Invite code deleted."
    end

    private

    def set_invite_code
      @invite_code = InviteCode.find(params[:id])
    end

    def invite_code_params
      # :code is never user-editable — has_secure_token assigns it on create.
      # :status is set via lifecycle (active on create, consumed via #redeem!).
      params.require(:invite_code).permit(:label, :expires_at)
    end
  end
end
