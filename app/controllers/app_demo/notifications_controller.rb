# frozen_string_literal: true

module AppDemo
  class NotificationsController < BaseController
    def index; end

    def create
      case params[:variant]
      when "notice"
        redirect_to app_demo_notifications_path, notice: "This is a notice message — informational and friendly."
      when "alert"
        redirect_to app_demo_notifications_path, alert: "This is an alert message — something went wrong."
      when "success"
        redirect_to app_demo_notifications_path, flash: { success: "This is a success message — action completed!" }
      when "warning"
        redirect_to app_demo_notifications_path, flash: { warning: "This is a warning message — proceed with caution." }
      when "turbo_toast"
        respond_to do |format|
          format.turbo_stream do
            render turbo_stream: turbo_stream.append(
              "flash_messages",
              partial: "admin/shared/flash_message",
              locals: { type: "success", message: "This toast was delivered via Turbo Stream (no redirect!)" }
            )
          end
        end
      when "broadcast_toast"
        AppDemo::DelayedNotificationJob.perform_later
        redirect_to app_demo_notifications_path, notice: "Broadcast scheduled — a toast will appear in ~2 seconds via Action Cable."
      else
        redirect_to app_demo_notifications_path, alert: "Unknown notification variant."
      end
    end
  end
end
