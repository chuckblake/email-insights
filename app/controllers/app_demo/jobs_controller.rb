# frozen_string_literal: true

module AppDemo
  class JobsController < BaseController
    def index; end

    def create
      task_id = SecureRandom.hex(4)
      AppDemo::SlowTaskJob.perform_later(task_id)

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.append("app_demo_tasks",
            partial: "app_demo/jobs/task_card",
            locals: { task_id: task_id })
        end
        format.html { redirect_to app_demo_jobs_path, notice: "Task started." }
      end
    end

    def redirect_demo
      AppDemo::RedirectJob.perform_later(app_demo_root_url)
      redirect_to app_demo_jobs_path, notice: "Redirect job queued — you'll be redirected to the dashboard in ~4 seconds."
    end
  end
end
