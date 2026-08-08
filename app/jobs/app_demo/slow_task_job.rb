# frozen_string_literal: true

class AppDemo::SlowTaskJob < ApplicationJob
  include BackgroundBroadcastable

  queue_as :default

  STREAM = :app_demo_jobs

  STEPS = [
    "Initializing task environment",
    "Loading configuration data",
    "Processing records",
    "Validating results",
    "Finalizing output"
  ].freeze

  def perform(task_id)
    5.times do |i|
      step = i + 1
      sleep rand(1.0..2.0)

      broadcast_replace STREAM,
        target: "app_demo_task_#{task_id}_progress",
        partial: "app_demo/jobs/progress",
        locals: { step: step, total: 5, task_id: task_id }

      broadcast_append STREAM,
        target: "app_demo_task_#{task_id}_log",
        partial: "app_demo/jobs/log_entry",
        locals: { step: step, message: STEPS[i] }

      # broadcast_log — sends a console.log message to the browser via custom Turbo Stream action
      broadcast_log STREAM, "[AppDemo::SlowTaskJob] Task #{task_id} — step #{step}/5: #{STEPS[i]}"
    end

    broadcast_replace STREAM,
      target: "app_demo_task_#{task_id}_progress",
      partial: "app_demo/jobs/complete",
      locals: { task_id: task_id }

    broadcast_log STREAM, "[AppDemo::SlowTaskJob] Task #{task_id} completed"

    # broadcast_remove — removes the task card from the DOM after a brief pause
    sleep 3
    broadcast_remove STREAM, target: "app_demo_task_#{task_id}"
  end
end
