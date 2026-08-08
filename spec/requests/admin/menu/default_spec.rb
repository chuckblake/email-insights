require "rails_helper"

RSpec.describe "Admin::Menu::Default", type: :request do
  fixtures :accounts, :users

  describe "GET /admin/menu/default" do
    it "redirects guests" do
      get admin_menu_default_path

      expect(response).not_to have_http_status(:ok)
    end

    it "renders for admins" do
      sign_in_as(users(:admin_user))
      get admin_menu_default_path

      expect(response).to have_http_status(:ok)
    end
  end
end
