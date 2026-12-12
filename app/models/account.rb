# frozen_string_literal: true

# == Schema Information
#
# Table name: accounts
# Database name: primary
#
#  id                      :bigint           not null, primary key
#  name                    :string           not null
#  subscription_expires_at :datetime
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#
class Account < ApplicationRecord
  include Sortable

  # restrict_with_error: deleting an account must never silently cascade into
  # deleting its users (one admin keystroke away from data loss). Remove or
  # reassign the users first, then delete the account.
  has_many :users, dependent: :restrict_with_error
  has_many :payments, dependent: :destroy
  has_one :pilot_profile, dependent: :destroy
  has_many :competitor_programs, dependent: :destroy
  has_many :evidence_items, dependent: :destroy
  has_many :weekly_reviews, dependent: :destroy
  has_many :journey_reports, dependent: :restrict_with_error

  validates :name, presence: true

  sortable_by :id, :name, :created_at, users_count: :scope,
    default: { column: :created_at, direction: :desc }

  scope :sort_by_users_count, ->(direction) {
    users = User.arel_table

    left_joins(:users)
      .group(Account.arel_table[:id])
      .reorder(users[:id].count.public_send(Sortable.arel_direction(direction)))
  }

  def paid?
    subscription_expires_at.present? && subscription_expires_at > Time.current
  end

  def subscription_expired?
    subscription_expires_at.present? && subscription_expires_at <= Time.current
  end

  def days_until_expiry
    return nil unless subscription_expires_at
    ((subscription_expires_at - Time.current) / 1.day).ceil
  end
end
