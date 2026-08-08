require "system_helper"

RSpec.describe "AppDemo UI Kit", type: :system do
  it "renders the UI kit page with CSS components" do
    visit app_demo_ui_path
    expect(page).to have_text("UI Kit")
    expect(page).to have_text("Page Headers")
    expect(page).to have_text("Badges")
    expect(page).to have_text("Buttons")
  end
end
