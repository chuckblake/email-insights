# frozen_string_literal: true

require "system_helper"

RSpec.describe "Beta early access", type: :system do
  it "takes a guest from the report gate to the homepage form and on to the survey placeholder" do
    visit report_path("summit-supply")
    within(".gate") { click_link "Get early access" }

    within("#early-access") do
      expect(page).to have_css("h2", text: "Coming soon — Email Insights Beta")
      expect(page).to have_css("label", text: "Work email", visible: true)
      fill_in "Work email", with: " Browser@Example.test "
      click_button "Get early access →"
    end

    expect(page).to have_text("Thanks — you are on the list.")
    signup = BetaSignup.find_by!(email: "browser@example.test")
    expect(page).to have_current_path("/beta_signups/#{signup.token}/survey")
    expect(page).to have_no_field("Work email")

    page.refresh
    expect(page).to have_text("Thanks — you are on the list.")
    expect(BetaSignup.where(email: "browser@example.test").count).to eq(1)
  end

  it "keeps an email the server rejects in the form with the inline error" do
    # The browser accepts this address; only the 254-character limit rejects it.
    too_long = "#{"a" * 64}@#{"b" * 63}.#{"c" * 63}.#{"d" * 62}"
    visit root_path

    within("#early-access") do
      fill_in "Work email", with: too_long
      click_button "Get early access →"
    end

    expect(page).to have_text("Enter a valid work email.")
    expect(page).to have_field("Work email", with: too_long)
    expect(BetaSignup.where(email: too_long)).to be_empty
  end
end
