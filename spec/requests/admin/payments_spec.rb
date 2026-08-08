require "rails_helper"

RSpec.describe "Admin::Payments", type: :request do
  fixtures :accounts, :users, :payments

  before { sign_in_as(users(:admin_user)) }

  describe "GET /admin/payments" do
    it "lists payments" do
      get admin_payments_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe "GET /admin/payments/:id" do
    it "shows a payment" do
      get admin_payment_path(payments(:completed_payment))
      expect(response).to have_http_status(:ok)
    end
  end
end
