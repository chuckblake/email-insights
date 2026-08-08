# frozen_string_literal: true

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
class InviteCode < ApplicationRecord
  include Searchable
  include Filterable
  include Sortable

  belongs_to :used_by_user, class_name: "User", optional: true
  belongs_to :created_by_user, class_name: "User"

  # Rails 8.2 requires a minimum token length of 24. Default (24) is plenty
  # — ~144 bits of entropy in URL-safe base64.
  has_secure_token :code

  enum :status, { active: 0, consumed: 1 }

  validates :label, length: { maximum: 120 }, allow_blank: true
  validates :expires_at,
    comparison: { greater_than: -> { Time.current } },
    allow_nil: true,
    on: :create

  searchable_by :code, :label
  filterable_by status: :enum,
    expires_at: :date_range,
    created_at: :date_range
  sortable_by :created_at, :code, :status,
    default: { column: :created_at, direction: :desc }

  scope :redeemable, -> {
    active.where("expires_at IS NULL OR expires_at > ?", Time.current)
  }

  def spent? = used_at.present?
  def expired? = expires_at&.past? || false
  def redeemable? = active? && !spent? && !expired?

  # Atomic single-use redemption.
  #
  # Two racing requests on the same fresh code will both call redeem!;
  # the conditional UPDATE guarantees exactly one wins. Returns true for
  # the winner, false for the loser (or for an already-spent / expired code).
  def redeem!(user:, now: Time.current)
    return false if expired?

    updated = self.class.where(id: id, used_at: nil).update_all(
      used_at: now,
      used_by_user_id: user.id,
      status: self.class.statuses[:consumed],
      updated_at: now
    )

    if updated == 1
      reload
      true
    else
      false
    end
  end

  # Derived status for display purposes. "expired" is not a real enum value;
  # it's a view-time overlay on active codes whose expires_at has passed.
  def display_status
    return "expired" if active? && expired?
    status
  end
end
