require "rails_helper"

# Regression: params[:return_to] must never accept an external URL — it is
# rendered as a link on the success/cancel pages, so an absolute or
# protocol-relative value is an open redirect.
RSpec.describe "Payments return_to sanitization", type: :request do
  fixtures :accounts, :users

  before { sign_in_as(users(:regular_user)) }

  it "stores an internal path" do
    get new_payment_path(return_to: "/settings/billing")

    expect(session[:payment_return_to]).to eq("/settings/billing")
  end

  it "rejects an absolute URL" do
    get new_payment_path(return_to: "https://evil.example.com/phish")

    expect(session[:payment_return_to]).to be_nil
  end

  it "rejects a protocol-relative URL" do
    get new_payment_path(return_to: "//evil.example.com/phish")

    expect(session[:payment_return_to]).to be_nil
  end
end
