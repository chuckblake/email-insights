require "rails_helper"

RSpec.describe AppDemo::SlowTaskJob, type: :job do
  before do
    allow_any_instance_of(AppDemo::SlowTaskJob).to receive(:sleep)
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_action_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_remove_to)
  end

  describe "#perform" do
    it "completes without error" do
      expect { AppDemo::SlowTaskJob.perform_now("test-123") }.not_to raise_error
    end
  end

  describe "queuing" do
    it "enqueues on the default queue" do
      expect {
        AppDemo::SlowTaskJob.perform_later("test-456")
      }.to have_enqueued_job.on_queue("default")
    end
  end
end
