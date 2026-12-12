require "system_helper"

RSpec.describe "Admin Panels", type: :system do
  fixtures :accounts, :users

  describe "Debug Panel" do
    it "is not visible by default" do
      sign_in_as(users(:admin_user))
      expect(page).to have_css("#debug_panel", visible: :all)
      expect(page).not_to have_css("[data-panel-storage-key-value='debug_panel'] [data-panel-target='trigger']:not(.hidden)")
    end

    it "becomes visible when visiting with ?debug=true" do
      sign_in_as(users(:admin_user), path: root_path(debug: true))
      expect(page).to have_css("[data-panel-storage-key-value='debug_panel'] [data-panel-target='trigger']:not(.hidden)")
    end

    it "shows environment info when opened" do
      sign_in_as(users(:admin_user), path: root_path(debug: true))
      trigger = find("[data-panel-storage-key-value='debug_panel'] [data-panel-target='trigger']")
      trigger.click
      expect(page).to have_text(Rails.env)
      expect(page).to have_text(RUBY_VERSION)
    end

    it "keeps the signed-in admin out of a separate browser session" do
      sign_in_as(users(:admin_user), path: root_path(debug: true))
      expect(page).to have_css("#debug_panel [data-panel-target='trigger']")

      using_session(:visitor) do
        visit root_path(debug: true)
        expect(page).not_to have_css("#debug_panel", visible: :all)
      end
    end

    it "shows current user info" do
      sign_in_as(users(:admin_user), path: root_path(debug: true))
      trigger = find("[data-panel-storage-key-value='debug_panel'] [data-panel-target='trigger']")
      trigger.click
      expect(page).to have_text(users(:admin_user).email_address)
    end

    it "hides when Off button is clicked" do
      sign_in_as(users(:admin_user), path: root_path(debug: true))
      trigger = find("[data-panel-storage-key-value='debug_panel'] [data-panel-target='trigger']")
      trigger.click
      click_button "Off"
      expect(page).not_to have_css("[data-panel-storage-key-value='debug_panel'] [data-panel-target='trigger']:not(.hidden)")
      # Verify it stays hidden on next page load
      visit root_path
      expect(page).not_to have_css("[data-panel-storage-key-value='debug_panel'] [data-panel-target='trigger']:not(.hidden)")
    end

    it "persists visibility across page navigation" do
      sign_in_as(users(:admin_user), path: root_path(debug: true))
      expect(page).to have_css("[data-panel-storage-key-value='debug_panel'] [data-panel-target='trigger']:not(.hidden)")
      visit root_path
      expect(page).to have_css("[data-panel-storage-key-value='debug_panel'] [data-panel-target='trigger']:not(.hidden)")
    end
  end

  it "omits staff panels from an anonymous response", driver: :rack_test do
    visit root_path
    expect(page).to have_http_status(:ok)
    expect(page).not_to have_css("#debug_panel, #admin_menu", visible: :all)
  end

  describe "Admin Menu" do
    context "as admin" do
      it "is not visible by default" do
        sign_in_as(users(:admin_user))
        expect(page).not_to have_css("[data-panel-storage-key-value='admin_menu'] [data-panel-target='trigger']:not(.hidden)")
      end

      it "becomes visible when visiting with ?admin=true" do
        sign_in_as(users(:admin_user), path: root_path(admin: true))
        expect(page).to have_css("[data-panel-storage-key-value='admin_menu'] [data-panel-target='trigger']:not(.hidden)")
      end

      it "opens panel with search input when trigger clicked" do
        sign_in_as(users(:admin_user), path: root_path(admin: true))
        trigger = find("[data-panel-storage-key-value='admin_menu'] [data-panel-target='trigger']")
        trigger.click
        expect(page).to have_css("input[name='q'][placeholder='Search users...']")
      end

      it "shows search results" do
        sign_in_as(users(:admin_user), path: root_path(admin: true))
        trigger = find("[data-panel-storage-key-value='admin_menu'] [data-panel-target='trigger']")
        trigger.click
        expect(page).to have_css("input[name='q']")
        fill_in "q", with: "user@"
        find("input[name='q']").native.send_keys(:return)
        expect(page).to have_text(users(:regular_user).email_address)
      end

      it "can impersonate a user" do
        sign_in_as(users(:admin_user), path: root_path(admin: true))
        trigger = find("[data-panel-storage-key-value='admin_menu'] [data-panel-target='trigger']")
        trigger.click
        expect(page).to have_css("input[name='q']")
        # Default shows recent users — find the impersonate button for regular_user
        expect(page).to have_text(users(:regular_user).email_address)
        within("[data-testid='user-row-#{users(:regular_user).id}']") do
          click_button "Impersonate"
        end
        expect(page).to have_text("impersonating")
      end

      it "shows Stop Impersonating button when impersonating" do
        # Start impersonation via direct request
        sign_in_as(users(:admin_user), path: root_path(admin: true))
        trigger = find("[data-panel-storage-key-value='admin_menu'] [data-panel-target='trigger']")
        trigger.click
        expect(page).to have_css("input[name='q']")
        within("[data-testid='user-row-#{users(:regular_user).id}']") do
          click_button "Impersonate"
        end
        expect(page).to have_text("impersonating")
        # Clear localStorage so panel state is fresh on next page load
        page.execute_script("localStorage.clear()")
        # Reopen admin menu — should show Stop Impersonating
        sign_in_as(users(:admin_user), path: root_path(admin: true))
        trigger = find("[data-panel-storage-key-value='admin_menu'] [data-panel-target='trigger']")
        trigger.click
        expect(page).to have_button("Stop Impersonating #{users(:regular_user).email_address}")
      end

      it "hides when Off button is clicked" do
        sign_in_as(users(:admin_user), path: root_path(admin: true))
        trigger = find("[data-panel-storage-key-value='admin_menu'] [data-panel-target='trigger']")
        trigger.click
        within("[data-panel-storage-key-value='admin_menu']") do
          click_button "Off"
        end
        expect(page).not_to have_css("[data-panel-storage-key-value='admin_menu'] [data-panel-target='trigger']:not(.hidden)")
      end

      it "closes panel when Escape is pressed" do
        sign_in_as(users(:admin_user), path: root_path(admin: true))
        trigger = find("[data-panel-storage-key-value='admin_menu'] [data-panel-target='trigger']")
        trigger.click
        expect(page).to have_css(".admin-menu__header")
        page.send_keys(:escape)
        # Panel should be hidden but trigger still visible
        expect(page).not_to have_css(".admin-menu__header")
        expect(page).to have_css("[data-panel-storage-key-value='admin_menu'] [data-panel-target='trigger']:not(.hidden)")
      end
    end

    context "as non-admin" do
      it "is not rendered" do
        sign_in_as(users(:regular_user))
        expect(page).not_to have_css("[data-panel-storage-key-value='admin_menu']")
      end
    end
  end
end
