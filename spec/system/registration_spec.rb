require "system_helper"

RSpec.describe "Registration", type: :system do
  fixtures :accounts

  # Public sign-up ships closed; this consent coverage opens it locally.
  before { allow(Rails.application.config).to receive(:registrations_open).and_return(true) }

  it "creates a new account and signs in" do
    visit new_registration_path

    fill_in "First name", with: "Test"
    fill_in "Last name", with: "User"
    fill_in "Email address", with: "newuser@example.com"
    fill_in "Password", with: "password123"
    fill_in "Password confirmation", with: "password123"
    click_button "Create Account"

    expect(page).to have_current_path(root_path)

    # Verify consent records were created
    new_user = User.find_by(email_address: "newuser@example.com")
    expect(new_user.user_consents.count).to eq(2)
    expect(new_user.registration_consents_accepted?).to be true
  end
end
