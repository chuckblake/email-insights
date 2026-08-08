require "rails_helper"

RSpec.describe User, "api keys", type: :model do
  fixtures :accounts, :users

  let(:user) { users(:regular_user) }

  it "round-trips generate -> find_by_api_key" do
    raw = user.generate_api_key!

    expect(User.find_by_api_key(raw)).to eq(user)
  end

  it "stores only a digest, never the raw token" do
    raw = user.generate_api_key!

    expect(user.reload.api_key_digest).not_to eq(raw)
    expect(user.api_key_prefix.length).to be < raw.length
  end

  it "rejects a tampered token with a valid prefix" do
    raw = user.generate_api_key!
    tampered = raw[0..-2] + (raw[-1] == "a" ? "b" : "a")

    expect(User.find_by_api_key(tampered)).to be_nil
  end

  it "rejects tokens after revocation" do
    raw = user.generate_api_key!
    user.revoke_api_key!

    expect(User.find_by_api_key(raw)).to be_nil
  end

  it "rejects nil and malformed tokens" do
    expect(User.find_by_api_key(nil)).to be_nil
    expect(User.find_by_api_key("not-a-key")).to be_nil
  end
end
