require "rails_helper"

RSpec.describe "Admin::Dashboard", type: :request do
  fixtures :accounts, :users

  describe "GET /admin" do
    context "as admin" do
      before { sign_in_as(users(:admin_user)) }

      it "returns success" do
        get admin_root_path
        expect(response).to have_http_status(:ok)
      end

      it "displays user and account counts" do
        get admin_root_path
        expect(response.body).to include("Users")
        expect(response.body).to include("Accounts")
      end
    end

    context "as regular user" do
      before { sign_in_as(users(:regular_user)) }

      it "redirects non-staff users" do
        get admin_root_path
        expect(response).to have_http_status(:redirect)
      end
    end

    context "as an admin-role user who is not staff" do
      it "redirects — the admin panel is gated on staff, not role" do
        users(:regular_user).update!(role: :admin, staff: false)
        sign_in_as(users(:regular_user))

        get admin_root_path
        expect(response).to redirect_to(root_path)
      end
    end

    context "as a staff user without the admin role" do
      it "allows access — staff alone grants the admin panel" do
        users(:regular_user).update!(role: :user, staff: true)
        sign_in_as(users(:regular_user))

        get admin_root_path
        expect(response).to have_http_status(:ok)
      end
    end

    context "as guest" do
      it "redirects unauthenticated users" do
        get admin_root_path
        expect(response).to have_http_status(:redirect)
      end
    end
  end
end
