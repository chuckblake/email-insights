require "rails_helper"

# Test-only controller: the concern ships unincluded, for app developers to
# add to pages that need an active subscription. Exercised via a request spec
# (never type: :controller) with a temporary route appended to the real route set.
class SubscriptionAuthorizationTestController < ApplicationController
  include SubscriptionAuthorization

  def show
    head :ok
  end
end

RSpec.describe "SubscriptionAuthorization", type: :request do
  fixtures :accounts, :users

  before(:all) do
    Rails.application.routes.disable_clear_and_finalize = true
    Rails.application.routes.draw do
      get "/subscription_authorization_test", to: "subscription_authorization_test#show"
    end
  end

  after(:all) do
    Rails.application.routes.disable_clear_and_finalize = false
    Rails.application.reload_routes!
  end

  describe "GET a subscription-gated action" do
    context "as a guest" do
      it "redirects to sign in" do
        get "/subscription_authorization_test"
        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a signed-in user with an expired subscription" do
      it "redirects to billing" do
        accounts(:default_account).update!(subscription_expires_at: 1.day.ago)
        sign_in_as(users(:regular_user))
        get "/subscription_authorization_test"
        expect(response).to redirect_to(settings_billing_path)
      end
    end

    context "as a signed-in user who never subscribed" do
      it "allows access" do
        sign_in_as(users(:regular_user))
        get "/subscription_authorization_test"
        expect(response).to have_http_status(:ok)
      end
    end

    context "as a staff user with an expired subscription" do
      it "allows access — staff bypass subscription gates" do
        accounts(:default_account).update!(subscription_expires_at: 1.day.ago)
        sign_in_as(users(:admin_user))
        get "/subscription_authorization_test"
        expect(response).to have_http_status(:ok)
      end
    end

    context "as an admin-role user who is not staff, with an expired subscription" do
      it "redirects to billing — the bypass is keyed on staff, not role" do
        accounts(:default_account).update!(subscription_expires_at: 1.day.ago)
        users(:regular_user).update!(role: :admin, staff: false)
        sign_in_as(users(:regular_user))
        get "/subscription_authorization_test"
        expect(response).to redirect_to(settings_billing_path)
      end
    end
  end
end
