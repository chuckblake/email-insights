require "rails_helper"

RSpec.describe "Admin::Users#search", type: :request do
  fixtures :accounts, :users

  describe "GET /admin/users/search" do
    context "as admin" do
      before { sign_in_as(users(:admin_user)) }

      it "returns matching users by email" do
        get search_admin_users_path, params: { q: "user@" }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(users(:regular_user).email_address)
      end

      it "returns matching users by first name" do
        get search_admin_users_path, params: { q: "Regular" }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(users(:regular_user).email_address)
      end

      it "returns recent users when query is empty" do
        get search_admin_users_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("admin-menu-search-results")
      end

      it "does not return users that don't match" do
        get search_admin_users_path, params: { q: "nonexistent@nowhere.com" }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("No users found")
      end
    end

    context "as non-admin" do
      before { sign_in_as(users(:regular_user)) }

      it "redirects to root" do
        get search_admin_users_path
        expect(response).to redirect_to(root_path)
      end
    end
  end
end
