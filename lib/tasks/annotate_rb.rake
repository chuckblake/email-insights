# frozen_string_literal: true

# Auto-load AnnotateRb rake tasks in development.
if Rails.env.development?
  unless ENV["ANNOTATERB_SKIP_ON_DB_TASKS"]
    require "annotate_rb"
    AnnotateRb::Core.load_rake_tasks
  end
end
