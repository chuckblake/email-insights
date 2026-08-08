require "rails_helper"

RSpec.describe "Admin::Accounts", type: :request do
  fixtures :accounts, :users

  before { sign_in_as(users(:admin_user)) }

  describe "GET /admin/accounts" do
    it "lists accounts" do
      get admin_accounts_path
      expect(response).to have_http_status(:ok)
    end

    it "supports sorting by a delegated custom sort" do
      get admin_accounts_path, params: { sort: "users_count", direction: "desc" }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Test Company")
    end
  end

  describe "GET /admin/accounts/:id" do
    it "shows an account" do
      get admin_account_path(accounts(:default_account))
      expect(response).to have_http_status(:ok)
    end
  end

  describe "PATCH /admin/accounts/:id" do
    it "updates an account" do
      account = accounts(:other_account)
      patch admin_account_path(account), params: {
        account: { name: "Renamed" }
      }
      expect(account.reload.name).to eq("Renamed")
    end
  end

  describe "DELETE /admin/accounts/:id" do
    it "refuses to destroy an account that still has users (restrict_with_error)" do
      expect {
        delete admin_account_path(accounts(:other_account))
      }.not_to change(Account, :count)

      expect(response).to redirect_to(admin_account_path(accounts(:other_account)))
      expect(flash[:alert]).to be_present
    end

    it "destroys an account with no users" do
      empty = Account.create!(name: "Empty Co")

      expect {
        delete admin_account_path(empty)
      }.to change(Account, :count).by(-1)
    end
  end
end
