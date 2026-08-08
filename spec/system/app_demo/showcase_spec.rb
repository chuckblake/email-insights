require "system_helper"

RSpec.describe "AppDemo Showcase", type: :system do
  it "renders the demo dashboard" do
    visit app_demo_root_path
    expect(page).to have_text("Dashboard")
  end

  it "navigates to the forms demo" do
    visit app_demo_forms_path
    expect(page).to have_text("Forms")
  end

  it "navigates to the UI kit demo" do
    visit app_demo_ui_path
    expect(page).to have_text("UI Kit")
  end

  it "has sidebar navigation links" do
    visit app_demo_root_path
    expect(page).to have_link("Streams")
    expect(page).to have_link("Jobs")
    expect(page).to have_link("Forms")
    expect(page).to have_link("Reveal")
    expect(page).to have_link("Panels")
    expect(page).to have_link("UI Kit")
    expect(page).to have_link("Back to Admin")
  end
end
