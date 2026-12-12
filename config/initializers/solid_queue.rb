# frozen_string_literal: true

# SolidQueue configuration.
#
# Queue names and worker thread counts live in config/queue.yml.
# Recurring (cron) jobs live in config/recurring.yml.
#
# This initializer is for Rails-app-level tweaks that don't belong in those
# YAMLs — e.g. environment-based queue name prefixing for staging isolation.

Rails.application.configure do
  # SolidQueue writes to the `queue` database connection defined in
  # config/database.yml. This keeps queue-table row churn off the primary
  # database and lets the queue pool be sized independently of the web pool.
  config.solid_queue.connects_to = { database: { writing: :queue } } unless Rails.env.test?

  # Staging queue isolation.
  # Staging and production sometimes share the same database (PR previews,
  # warm staging). Prefixing the Active Job queue name keeps staging workers
  # from picking up production jobs (and vice versa).
  #
  # Unlike GoodJob's queue_string prefix, `queue_name_prefix` is applied at
  # enqueue time — staging jobs are written as "staging_default" and a
  # worker configured for "default" will not pick them up.
  if Rails.env.staging?
    config.active_job.queue_name_prefix = "staging"
    config.active_job.queue_name_delimiter = "_"
  end
end
