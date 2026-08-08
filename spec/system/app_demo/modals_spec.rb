require "system_helper"

RSpec.describe "AppDemo Modals", type: :system do
  let!(:admin) { User.find_by(email_address: "admin@example.com") }

  describe "backend-loaded content modal" do
    before { visit app_demo_modals_path }

    it "opens modal and loads user details from backend" do
      # Switch to the Backend Content tab
      click_button "Backend Content"
      find("#modal-user-#{admin.id}").click
      expect(page).to have_text("Loaded from backend")
    end

    it "closes modal on Escape key" do
      click_button "Backend Content"
      find("#modal-user-#{admin.id}").click
      expect(page).to have_css(".modal-panel.opacity-100")
      find("body").send_keys(:escape)
      expect(page).not_to have_css(".modal-panel.opacity-100")
    end
  end
end
