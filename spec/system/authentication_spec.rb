require "system_helper"

RSpec.describe "Authentication", type: :system do
  fixtures :accounts, :users

  it "logs in via password and logs out via admin panel" do
    visit new_session_path

    # Toggle from magic link to password form
    click_button "Use password instead"

    # Scope to the password form to avoid ambiguous "Email" matches
    within("[data-signin-toggle-target='password']") do
      fill_in "Email", with: users(:admin_user).email_address
      fill_in "Password", with: "password"
      click_button "Sign In"
    end

    expect(page).to have_current_path(root_path)

    # Sign out is in the admin header
    visit admin_root_path
    click_button "Sign out"

    expect(page).to have_current_path(root_path)
  end
end
