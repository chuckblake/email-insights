require "rails_helper"

# == Schema Information
#
# Table name: users
# Database name: primary
#
#  id                 :bigint           not null, primary key
#  api_key_created_at :datetime
#  api_key_digest     :string
#  api_key_prefix     :string
#  confirmed_at       :datetime
#  email_address      :string           not null
#  first_name         :string           not null
#  global_uuid        :string
#  last_name          :string           not null
#  metadata           :jsonb
#  password_digest    :string           not null
#  role               :integer          default(1), not null
#  staff              :boolean          default(FALSE), not null
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  account_id         :bigint           not null
#
# Indexes
#
#  index_users_on_account_id      (account_id)
#  index_users_on_api_key_prefix  (api_key_prefix) UNIQUE WHERE (api_key_prefix IS NOT NULL)
#  index_users_on_email_address   (email_address) UNIQUE
#  index_users_on_global_uuid     (global_uuid) UNIQUE
#  index_users_on_staff           (staff) WHERE staff
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#
RSpec.describe User, type: :model do
  fixtures :accounts, :users, :connected_services

  describe "validations" do
    it "requires an email address" do
      user = User.new(email_address: nil)
      expect(user).not_to be_valid
      expect(user.errors[:email_address]).to include("can't be blank")
    end

    it "requires a unique email address" do
      existing = users(:admin_user)
      user = User.new(email_address: existing.email_address)
      expect(user).not_to be_valid
      expect(user.errors[:email_address]).to include("has already been taken")
    end

    it "requires a first name" do
      user = User.new(first_name: nil)
      expect(user).not_to be_valid
      expect(user.errors[:first_name]).to include("can't be blank")
    end

    it "requires a last name" do
      user = User.new(last_name: nil)
      expect(user).not_to be_valid
      expect(user.errors[:last_name]).to include("can't be blank")
    end
  end

  describe "#name" do
    it "returns first and last name" do
      user = users(:admin_user)
      expect(user.name).to eq("Admin User")
    end
  end

  describe "#confirmed?" do
    it "returns true when confirmed_at is set" do
      expect(users(:admin_user)).to be_confirmed
    end

    it "returns false when confirmed_at is nil" do
      expect(users(:unconfirmed_user)).not_to be_confirmed
    end
  end

  describe "#confirm!" do
    it "sets confirmed_at" do
      user = users(:unconfirmed_user)
      user.confirm!
      expect(user.reload).to be_confirmed
    end
  end

  describe "#oauth_user?" do
    it "returns true when user has connected services" do
      expect(users(:regular_user)).to be_oauth_user
    end

    it "returns false when user has no connected services" do
      expect(users(:unconfirmed_user)).not_to be_oauth_user
    end
  end

  describe "roles" do
    it "supports user and admin roles" do
      expect(users(:admin_user)).to be_admin
      expect(users(:regular_user)).to be_user
    end

    it "keeps stable integer values for the enum" do
      expect(User.roles).to eq("user" => 1, "admin" => 2)
    end
  end

  describe "staff" do
    it "defaults to false" do
      user = User.create_with_account(
        email_address: "new-#{SecureRandom.hex(4)}@example.com",
        password: "password",
        first_name: "New",
        last_name: "User"
      )
      expect(user).not_to be_staff
    end

    it "is independent of the role enum" do
      user = users(:regular_user)
      user.update!(role: :admin)
      expect(user).not_to be_staff

      user.update!(role: :user, staff: true)
      expect(user).to be_staff
    end
  end

  describe ".authors" do
    it "returns only admin users" do
      expect(User.authors).to match_array([users(:admin_user)])
    end
  end

  describe "token generation" do
    it "generates a confirmation token" do
      user = users(:admin_user)
      token = user.generate_token_for(:confirmation)
      expect(token).to be_present
    end

    it "generates a password reset token" do
      user = users(:admin_user)
      token = user.generate_token_for(:password_reset)
      expect(token).to be_present
    end

    it "generates a magic link token" do
      user = users(:admin_user)
      token = user.generate_token_for(:magic_link)
      expect(User.find_by_token_for(:magic_link, token)).to eq(user)
    end

    it "invalidates magic link tokens once a new session is created" do
      user = users(:admin_user)
      token = user.generate_token_for(:magic_link)

      user.sessions.create!
      expect(User.find_by_token_for(:magic_link, token)).to be_nil
    end

    it "expires magic link tokens after 15 minutes" do
      user = users(:admin_user)
      token = user.generate_token_for(:magic_link)

      travel_to 16.minutes.from_now do
        expect(User.find_by_token_for(:magic_link, token)).to be_nil
      end
    end
  end

  describe "consent methods" do
    fixtures :user_consents

    describe "#accept_consent" do
      it "creates consent records for registration" do
        user = users(:unconfirmed_user)
        expect { user.accept_consent(:registration) }.to change(UserConsent, :count).by(2)
      end

      it "creates a single consent record for a specific type" do
        user = users(:unconfirmed_user)
        expect { user.accept_consent(:terms_of_use) }.to change(UserConsent, :count).by(1)
      end
    end

    describe "#consent_accepted?" do
      it "returns true when consent exists" do
        expect(users(:admin_user).consent_accepted?(:terms_of_use)).to be true
      end

      it "returns false when no consent exists" do
        expect(users(:unconfirmed_user).consent_accepted?(:terms_of_use)).to be false
      end
    end

    describe "#registration_consents_accepted?" do
      it "returns true when all registration consents exist" do
        expect(users(:admin_user).registration_consents_accepted?).to be true
      end

      it "returns false when consents are missing" do
        expect(users(:unconfirmed_user).registration_consents_accepted?).to be false
      end
    end
  end
end
