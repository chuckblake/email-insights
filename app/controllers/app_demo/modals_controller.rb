# frozen_string_literal: true

module AppDemo
  class ModalsController < BaseController
    before_action :set_message, only: [:update, :destroy]

    def index
      @messages = AppDemo::Message.order(created_at: :desc)
    end

    def create
      @message = AppDemo::Message.create!(
        content: message_params[:content],
        author: current_user&.name.presence || "Demo User"
      )

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to app_demo_modals_path }
      end
    end

    def update
      @message.update!(message_params)

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to app_demo_modals_path }
      end
    end

    def destroy
      @message.destroy!

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to app_demo_modals_path }
      end
    end

    private

    def set_message
      @message = AppDemo::Message.find(params[:id])
    end

    def message_params
      params.require(:message).permit(:content)
    end
  end
end
