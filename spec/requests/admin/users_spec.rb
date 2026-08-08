require "rails_helper"

RSpec.describe "Admin::Users", type: :request do
  fixtures :accounts, :users

  before { sign_in_as(users(:admin_user)) }

  describe "GET /admin/users" do
    it "lists users" do
      get admin_users_path
      expect(response).to have_http_status(:ok)
    end

    it "supports sorting by a declared association column" do
      get admin_users_path, params: { sort: "account_name", direction: "asc" }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(users(:other_account_user).email_address)
    end
  end

  describe "GET /admin/users/:id" do
    it "shows a user" do
      get admin_user_path(users(:regular_user))
      expect(response).to have_http_status(:ok)
    end
  end

  describe "GET /admin/users/new" do
    it "renders the new user form" do
      get new_admin_user_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /admin/users" do
    it "creates a user" do
      expect {
        post admin_users_path, params: {
          user: {
            email_address: "created@example.com",
            first_name: "Created",
            last_name: "User",
            role: "user",
            password: "password",
            password_confirmation: "password"
          }
        }
      }.to change(User, :count).by(1)
    end
  end

  describe "PATCH /admin/users/:id" do
    it "updates a user" do
      user = users(:regular_user)
      patch admin_user_path(user), params: {
        user: { first_name: "Updated" }
      }
      expect(user.reload.first_name).to eq("Updated")
    end

    it "grants and revokes staff on other users" do
      user = users(:regular_user)

      patch admin_user_path(user), params: { user: { staff: "1" } }
      expect(user.reload.staff?).to be true

      patch admin_user_path(user), params: { user: { staff: "0" } }
      expect(user.reload.staff?).to be false
    end

    it "ignores staff changes to the signed-in staff user's own record" do
      patch admin_user_path(users(:admin_user)), params: { user: { staff: "0" } }
      expect(users(:admin_user).reload.staff?).to be true
    end
  end

  describe "DELETE /admin/users/:id" do
    it "destroys a user" do
      user = users(:other_account_user)
      expect {
        delete admin_user_path(user)
      }.to change(User, :count).by(-1)
    end
  end
end
