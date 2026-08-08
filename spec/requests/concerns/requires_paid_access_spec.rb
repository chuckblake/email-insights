require "rails_helper"

# Test-only controller: the concern ships unincluded, for app developers to
# add to premium-only features. Exercised via a request spec (never
# type: :controller) with a temporary route appended to the real route set.
class RequiresPaidAccessTestController < ApplicationController
  include RequiresPaidAccess

  def show
    head :ok
  end
end

RSpec.describe "RequiresPaidAccess", type: :request do
  fixtures :accounts, :users

  before(:all) do
    Rails.application.routes.disable_clear_and_finalize = true
    Rails.application.routes.draw do
      get "/requires_paid_access_test", to: "requires_paid_access_test#show"
    end
  end

  after(:all) do
    Rails.application.routes.disable_clear_and_finalize = false
    Rails.application.reload_routes!
  end

  describe "GET a paywalled action" do
    context "as a guest" do
      it "redirects to sign in" do
        get "/requires_paid_access_test"
        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a signed-in user without a paid account" do
      it "redirects to the payment page" do
        sign_in_as(users(:regular_user))
        get "/requires_paid_access_test"
        expect(response).to redirect_to(new_payment_path)
      end
    end

    context "as a signed-in user with a paid account" do
      it "allows access" do
        accounts(:default_account).update!(subscription_expires_at: 1.month.from_now)
        sign_in_as(users(:regular_user))
        get "/requires_paid_access_test"
        expect(response).to have_http_status(:ok)
      end
    end

    context "as a staff user without a paid account" do
      it "allows access — staff bypass the paywall" do
        sign_in_as(users(:admin_user))
        get "/requires_paid_access_test"
        expect(response).to have_http_status(:ok)
      end
    end

    context "as an admin-role user who is not staff, without a paid account" do
      it "redirects to the payment page — the bypass is keyed on staff, not role" do
        users(:regular_user).update!(role: :admin, staff: false)
        sign_in_as(users(:regular_user))
        get "/requires_paid_access_test"
        expect(response).to redirect_to(new_payment_path)
      end
    end

    context "as a non-admin staff user without a paid account" do
      it "allows access" do
        users(:regular_user).update!(role: :user, staff: true)
        sign_in_as(users(:regular_user))
        get "/requires_paid_access_test"
        expect(response).to have_http_status(:ok)
      end
    end
  end
end
