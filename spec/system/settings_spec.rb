require "system_helper"

RSpec.describe "Settings", type: :system do
  fixtures :accounts, :users, :connected_services

  it "updates account name" do
    sign_in_as(users(:regular_user))
    visit settings_account_path

    fill_in "account_name", with: "Updated Company"
    click_button "Save changes"

    expect(page).to have_content("Account updated")
  end

  it "updates password for non-OAuth user" do
    sign_in_as(users(:other_account_user))
    visit settings_password_path

    fill_in "current_password", with: "password"
    fill_in "user_password", with: "newpassword123"
    fill_in "user_password_confirmation", with: "newpassword123"
    click_button "Update password"

    expect(page).to have_content("Password updated")
  end
end
