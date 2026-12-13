# frozen_string_literal: true

require "rails_helper"

RSpec.describe BetaSignup do
  # 64 + 1 + 63 + 1 + 63 + 1 + 61 = 254 characters; labels stay within DNS limits.
  let(:longest_email) { "#{"a" * 64}@#{"b" * 63}.#{"c" * 63}.#{"d" * 61}" }

  describe "email normalization" do
    it "strips and downcases before saving" do
      signup = described_class.capture(" Person@Example.test ")

      expect(signup).to be_persisted
      expect(signup.reload.email).to eq("person@example.test")
    end
  end

  describe "email validation" do
    {
      "blank" => "",
      "whitespace only" => "   ",
      "missing" => nil,
      "malformed" => "not-an-email",
      "255 characters" => "#{"a" * 64}@#{"b" * 63}.#{"c" * 63}.#{"d" * 62}"
    }.each do |description, email|
      it "rejects a #{description} email with one message and saves nothing" do
        signup = nil

        expect { signup = described_class.capture(email) }.not_to change(described_class, :count)

        expect(signup).not_to be_persisted
        expect(signup.errors[:email]).to eq(["Enter a valid work email."])
        expect(signup.errors.attribute_names).to eq([:email])
      end
    end

    it "never truncates an overlong email" do
      email = "#{longest_email}x"

      signup = described_class.capture(email)

      expect(signup.email).to eq(email)
      expect(signup.email.length).to eq(255)
    end

    it "accepts the 254-character boundary unchanged" do
      expect(longest_email.length).to eq(254)

      signup = described_class.capture(longest_email)

      expect(signup).to be_persisted
      expect(signup.reload.email).to eq(longest_email)
    end

    it "accepts personal domains" do
      expect(described_class.capture("someone@gmail.com")).to be_persisted
    end
  end

  describe ".capture" do
    it "issues a random 24-character token per row" do
      first = described_class.capture("first@example.test")
      second = described_class.capture("second@example.test")

      expect(first.token).to match(/\A[[:alnum:]]{24}\z/)
      expect(second.token).to match(/\A[[:alnum:]]{24}\z/)
      expect(first.token).not_to eq(second.token)
    end

    it "returns the saved row unchanged for a normalized duplicate" do
      original = described_class.capture("person@example.test")
      saved = original.reload.attributes

      travel 5.seconds do
        duplicate = nil

        expect { duplicate = described_class.capture(" PERSON@Example.TEST ") }
          .not_to change(described_class, :count)

        expect(duplicate).to be_persisted
        expect(duplicate.id).to eq(original.id)
        expect(duplicate.token).to eq(original.token)
        expect(original.reload.attributes).to eq(saved)
      end
    end
  end

  describe "database constraints" do
    it "rejects a second row with the same email even without the model" do
      described_class.capture("unique@example.test")

      expect {
        described_class.insert_all!([{ email: "unique@example.test", token: SecureRandom.base58(24) }])
      }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "rejects a reused token" do
      existing = described_class.capture("token-owner@example.test")

      expect {
        described_class.insert_all!([{ email: "other-owner@example.test", token: existing.token }])
      }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end
end
