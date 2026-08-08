require "rails_helper"

RSpec.describe "Api::V1::Me", type: :request do
  fixtures :accounts, :users

  it "rejects requests without a bearer token" do
    get "/api/v1/me"

    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).to eq("ok" => false, "error" => "Unauthorized")
  end

  it "rejects a revoked key" do
    user = users(:regular_user)
    raw = user.generate_api_key!
    user.revoke_api_key!

    get "/api/v1/me", headers: { "Authorization" => "Bearer #{raw}" }

    expect(response).to have_http_status(:unauthorized)
  end

  it "returns the authenticated user's profile" do
    user = users(:regular_user)
    raw = user.generate_api_key!

    get "/api/v1/me", headers: { "Authorization" => "Bearer #{raw}" }

    expect(response).to have_http_status(:ok)
    body = response.parsed_body
    expect(body["ok"]).to be(true)
    expect(body.dig("result", "user", "email_address")).to eq(user.email_address)
  end
end
