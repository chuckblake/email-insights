require "system_helper"

RSpec.describe "Admin Users", type: :system do
  fixtures :accounts, :users

  before { sign_in_as(users(:admin_user)) }

  it "lists users and views user detail" do
    visit admin_users_path

    expect(page).to have_content("user@example.com")

    click_link "user@example.com"

    expect(page).to have_content("Regular")
    expect(page).to have_content("User Details")
  end
end
