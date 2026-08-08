# == Schema Information
#
# Table name: invite_codes
# Database name: primary
#
#  id                 :bigint           not null, primary key
#  code               :string           not null
#  expires_at         :datetime
#  label              :string
#  status             :integer          default(0), not null
#  used_at            :datetime
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  created_by_user_id :bigint           not null
#  used_by_user_id    :bigint
#
# Indexes
#
#  index_invite_codes_on_code                (code) UNIQUE
#  index_invite_codes_on_created_by_user_id  (created_by_user_id)
#  index_invite_codes_on_expires_at          (expires_at)
#  index_invite_codes_on_used_at             (used_at)
#  index_invite_codes_on_used_by_user_id     (used_by_user_id)
#
# Foreign Keys
#
#  fk_rails_...  (created_by_user_id => users.id)
#  fk_rails_...  (used_by_user_id => users.id)
#
require "rails_helper"

RSpec.describe InviteCode, type: :model do
  fixtures :accounts, :users, :invite_codes

  let(:admin) { users(:admin_user) }
  let(:regular) { users(:regular_user) }

  describe "validations" do
    it "rejects expires_at in the past on create" do
      code = InviteCode.new(expires_at: 1.day.ago, created_by_user: admin)
      expect(code).to be_invalid
      expect(code.errors[:expires_at]).to be_present
    end

    it "allows expires_at in the future on create" do
      code = InviteCode.new(expires_at: 1.day.from_now, created_by_user: admin)
      expect(code).to be_valid
    end

    it "allows nil expires_at" do
      code = InviteCode.new(created_by_user: admin)
      expect(code).to be_valid
    end

    it "rejects a label longer than 120 characters" do
      code = InviteCode.new(label: "x" * 121, created_by_user: admin)
      expect(code).to be_invalid
      expect(code.errors[:label]).to include(match(/too long/))
    end
  end

  describe "scopes" do
    describe ".redeemable" do
      it "includes active codes with no expiration" do
        expect(InviteCode.redeemable).to include(invite_codes(:active_code))
      end

      it "excludes consumed codes" do
        expect(InviteCode.redeemable).not_to include(invite_codes(:spent_code))
      end

      it "excludes expired codes" do
        expect(InviteCode.redeemable).not_to include(invite_codes(:expired_code))
      end

      it "is empty when no codes are redeemable" do
        InviteCode.delete_all
        expect(InviteCode.redeemable).to be_empty
      end
    end
  end

  describe "has_secure_token :code" do
    it "assigns a 24-character code on save" do
      code = InviteCode.create!(created_by_user: admin)
      expect(code.code.length).to eq(24)
    end

    it "enforces uniqueness at the database level" do
      InviteCode.create!(code: "DUPLICATED00000000000000", created_by_user: admin)
      duplicate = InviteCode.new(code: "DUPLICATED00000000000000", created_by_user: admin)
      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "#spent?" do
    it "is true when used_at is set" do
      expect(invite_codes(:spent_code)).to be_spent
    end

    it "is false when used_at is nil" do
      expect(invite_codes(:active_code)).not_to be_spent
    end
  end

  describe "#expired?" do
    it "is true when expires_at is in the past" do
      expect(invite_codes(:expired_code)).to be_expired
    end

    it "is false when expires_at is nil" do
      expect(invite_codes(:active_code)).not_to be_expired
    end
  end

  describe "#redeemable?" do
    it "is true for an active, unexpired, unconsumed code" do
      expect(invite_codes(:active_code)).to be_redeemable
    end

    it "is false for a consumed code" do
      expect(invite_codes(:spent_code)).not_to be_redeemable
    end

    it "is false for an expired code" do
      expect(invite_codes(:expired_code)).not_to be_redeemable
    end
  end

  describe "#redeem!" do
    it "marks the code consumed and returns true on a fresh code" do
      code = invite_codes(:active_code)
      result = code.redeem!(user: regular)
      expect(result).to be true
      expect(code.reload).to be_spent
      expect(code).to be_consumed
      expect(code.used_by_user_id).to eq(regular.id)
    end

    it "returns false and does not mutate on an already-spent code" do
      code = invite_codes(:spent_code)
      original_used_by = code.used_by_user_id
      result = code.redeem!(user: admin)
      expect(result).to be false
      expect(code.reload.used_by_user_id).to eq(original_used_by)
    end

    it "returns false on an expired code without writing" do
      code = invite_codes(:expired_code)
      result = code.redeem!(user: regular)
      expect(result).to be false
      expect(code.reload).not_to be_spent
    end
  end

  describe "#display_status" do
    it "returns the status for active unexpired codes" do
      expect(invite_codes(:active_code).display_status).to eq("active")
    end

    it "returns the status for consumed codes" do
      expect(invite_codes(:spent_code).display_status).to eq("consumed")
    end

    it "returns 'expired' for active-but-past-expiration codes" do
      expect(invite_codes(:expired_code).display_status).to eq("expired")
    end
  end
end
