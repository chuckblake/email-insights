# frozen_string_literal: true

require "rails_helper"

RSpec.describe Onboarding::Checklist do
  fixtures :accounts, :users

  describe "completion computed from account data" do
    it "computes each step from real account data, never a stored flag" do
      account = accounts(:default_account)
      checklist = described_class.for(account)

      api_key_step = described_class::STEPS.find { |s| s.key == :api_key }
      expect(checklist.complete?(api_key_step)).to be(false)

      users(:admin_user).generate_api_key!
      expect(api_key_step.complete?(account)).to be(true)
    end

    it "counts completed steps against the total" do
      checklist = described_class.for(accounts(:default_account))

      expect(checklist.total).to eq(described_class::STEPS.size)
      expect(checklist.completed_count).to be_between(0, checklist.total)
    end
  end

  # Anti-rot guard: every declared step must point at a real route and a real
  # /support section. If a future change renames a route or a support anchor,
  # this fails instead of letting onboarding silently link to nowhere.
  describe "manifest integrity" do
    let(:support_anchors) do
      Dir[Rails.root.join("app/views/support/_*.html.erb")]
        .flat_map { |f| File.read(f).scan(/<section id="([^"]+)"/).flatten }
    end

    it "every step's route helper is callable with no args, exactly as the view calls it" do
      # The checklist partial renders `public_send(step.route)` with no args, so
      # respond_to? is not enough — a helper that needs a param (e.g. :slug) would
      # pass that and then raise UrlGenerationError on render. Mirror the real call.
      described_class::STEPS.each do |step|
        expect { Rails.application.routes.url_helpers.public_send(step.route) }.not_to raise_error,
          "step #{step.key} route #{step.route} is not callable with no args (the way the card renders it)"
      end
    end

    it "every step points at a real /support section anchor" do
      described_class::STEPS.each do |step|
        expect(support_anchors).to include(step.support_anchor),
          "step #{step.key} links to /support##{step.support_anchor}, which no support partial defines"
      end
    end
  end
end
