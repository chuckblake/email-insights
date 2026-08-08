# frozen_string_literal: true

namespace :solid_queue do
  desc "Show queue status"
  task status: :environment do
    ready = SolidQueue::ReadyExecution.group(:queue_name).count
    claimed = SolidQueue::ClaimedExecution.joins(:job).group("solid_queue_jobs.queue_name").count
    failed = SolidQueue::FailedExecution.joins(:job).group("solid_queue_jobs.queue_name").count
    scheduled = SolidQueue::ScheduledExecution.joins(:job).group("solid_queue_jobs.queue_name").count

    queues = (ready.keys + claimed.keys + failed.keys + scheduled.keys).uniq.sort
    puts "Queue Status:"
    queues.each do |queue|
      puts "  #{queue}: " \
           "ready=#{ready[queue].to_i} " \
           "claimed=#{claimed[queue].to_i} " \
           "scheduled=#{scheduled[queue].to_i} " \
           "failed=#{failed[queue].to_i}"
    end
    puts "  Total jobs: #{SolidQueue::Job.count}"
  end

  desc "Clean up stale worker/dispatcher processes"
  task cleanup_processes: :environment do
    stale = SolidQueue::Process.where("last_heartbeat_at < ?", 5.minutes.ago)
    count = stale.count
    stale.delete_all
    puts "Cleaned up #{count} stale processes"
  end
end
