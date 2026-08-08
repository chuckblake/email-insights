# frozen_string_literal: true

module AppDemo
  class DelayedNotificationJob < ApplicationJob
    include BackgroundBroadcastable

    queue_as :default

    def perform
      sleep 2

      broadcast_flash(:app_demo_notifications, :success, "This toast was broadcast from a background job!")
    end
  end
end
