# frozen_string_literal: true

require "system_helper"

RSpec.describe "Reading a weekly journey", type: :system do
  fixtures :accounts, :users

  it "filters a profile, follows a citation across profiles and opens a message" do
    sign_in_as(users(:regular_user))
    visit report_path("summit-supply")
    within(".filters") { click_button "Subscriber" }
    expect(page).to have_no_css("#event-12", visible: true)
    within(".sources", match: :first) { click_link "#7 · Welcome to the trail" }
    expect(page).to have_css("#event-12", visible: true)
    within("#event-12") { click_button "View email" }
    within("dialog[open]") do
      expect(page).to have_text("Your Trail Pack is waiting in your cart.")
      click_button "Close"
    end
    expect(page).to have_no_css("dialog[open]")
  end
end
