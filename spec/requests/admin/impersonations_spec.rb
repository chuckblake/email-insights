require "rails_helper"

RSpec.describe "Admin::Impersonations", type: :request do
  fixtures :accounts, :users

  let(:admin) { users(:admin_user) }
  let(:target) { users(:regular_user) }

  before { sign_in_as(admin) }

  describe "POST /admin/users/:id/impersonate" do
    it "redirects to root with notice" do
      post impersonate_admin_user_path(target)
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to include(target.name)
    end

    it "makes subsequent requests appear as the impersonated user" do
      post impersonate_admin_user_path(target)
      get settings_general_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(target.first_name)
    end

    it "preserves admin access to admin panel while impersonating" do
      post impersonate_admin_user_path(target)
      get admin_root_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe "DELETE /admin/stop_impersonating" do
    before { post impersonate_admin_user_path(target) }

    it "stops impersonating and redirects to admin users" do
      delete admin_stop_impersonating_path
      expect(response).to redirect_to(admin_users_path)
      expect(flash[:notice]).to include("Stopped")
    end

    it "restores admin identity for subsequent requests" do
      delete admin_stop_impersonating_path
      get settings_general_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(admin.first_name)
    end
  end

  describe "POST /admin/test_as_new_user" do
    it "redirects to root" do
      post admin_test_as_new_user_path
      expect(response).to redirect_to(root_path)
    end

    it "makes authenticated pages redirect to sign in" do
      post admin_test_as_new_user_path
      get settings_general_path
      expect(response).to redirect_to(new_session_path)
    end

    it "preserves admin access to admin panel" do
      post admin_test_as_new_user_path
      get admin_root_path
      expect(response).to have_http_status(:ok)
    end

    it "stops active impersonation first" do
      post impersonate_admin_user_path(target)
      post admin_test_as_new_user_path
      get admin_root_path
      expect(response).to have_http_status(:ok)
    end

    it "shows signed-out view on public pages" do
      post admin_test_as_new_user_path
      get root_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Sign In")
      expect(response.body).not_to include("Signed in as")
    end
  end

  describe "DELETE /admin/stop_impersonating (anonymous mode)" do
    before { post admin_test_as_new_user_path }

    it "exits anonymous mode and restores normal access" do
      delete admin_stop_impersonating_path
      expect(response).to redirect_to(admin_users_path)
      get settings_general_path
      expect(response).to have_http_status(:ok)
    end
  end

  context "as non-staff" do
    before { sign_in_as(target) }

    it "cannot impersonate" do
      post impersonate_admin_user_path(admin)
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to include("Not authorized")
    end

    it "cannot enter anonymous mode" do
      post admin_test_as_new_user_path
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to include("Not authorized")
    end
  end

  context "as an admin-role user who is not staff" do
    it "cannot impersonate — impersonation is gated on staff, not role" do
      target.update!(role: :admin, staff: false)
      sign_in_as(target)

      post impersonate_admin_user_path(admin)
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to include("Not authorized")
    end
  end
end
