require "rails_helper"

RSpec.describe AppDemo::DelayedNotificationJob, type: :job do
  before do
    allow_any_instance_of(AppDemo::DelayedNotificationJob).to receive(:sleep)
    allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
  end

  describe "#perform" do
    it "completes without error" do
      expect { AppDemo::DelayedNotificationJob.perform_now }.not_to raise_error
    end
  end
end
