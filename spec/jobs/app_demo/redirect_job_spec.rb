require "rails_helper"

RSpec.describe AppDemo::RedirectJob, type: :job do
  before do
    allow_any_instance_of(AppDemo::RedirectJob).to receive(:sleep)
    allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_action_to)
  end

  describe "#perform" do
    it "completes without error" do
      expect { AppDemo::RedirectJob.perform_now("https://example.com") }.not_to raise_error
    end
  end
end
