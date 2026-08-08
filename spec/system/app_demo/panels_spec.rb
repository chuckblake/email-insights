require "system_helper"

RSpec.describe "AppDemo Panels", type: :system do
  let!(:admin) { User.find_by(email_address: "admin@example.com") }

  before { visit app_demo_panels_path }

  describe "backend-loaded panel with openWithSrc" do
    it "opens panel and loads user details from backend" do
      find("#panel-user-#{admin.id}").click
      expect(page).to have_text("Loaded from backend")
    end
  end
end
