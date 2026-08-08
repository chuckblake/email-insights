require "system_helper"

RSpec.describe "AppDemo Reveal", type: :system do
  let!(:admin) { User.find_by(email_address: "admin@example.com") }

  before { visit app_demo_reveals_path }

  describe "static content with links and buttons" do
    it "shows the default panel on load" do
      expect(page).to have_css("#reveal-panel-overview:not(.hidden)")
      expect(page).to have_css("#reveal-panel-settings.hidden", visible: :hidden)
    end

    it "switches panels via button click" do
      find("#reveal-tab-settings").click
      expect(page).to have_css("#reveal-panel-settings:not(.hidden)")
      expect(page).to have_css("#reveal-panel-overview.hidden", visible: :hidden)
    end

    it "switches panels via link click" do
      find("#reveal-tab-danger").click
      expect(page).to have_css("#reveal-panel-danger:not(.hidden)")
      expect(page).to have_css("#reveal-panel-overview.hidden", visible: :hidden)
    end

    it "returns to first panel" do
      find("#reveal-tab-settings").click
      find("#reveal-tab-overview").click
      expect(page).to have_css("#reveal-panel-overview:not(.hidden)")
      expect(page).to have_css("#reveal-panel-settings.hidden", visible: :hidden)
    end
  end

  describe "backend-loaded content via select" do
    it "loads user card from backend" do
      find("#reveal-user-select").select(admin.email_address)
      expect(page).to have_text("Loaded from backend")
    end
  end
end
