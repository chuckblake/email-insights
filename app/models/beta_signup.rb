# frozen_string_literal: true

# == Schema Information
#
# Table name: beta_signups
# Database name: primary
#
#  id         :bigint           not null, primary key
#  email      :string           not null
#  token      :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
# Indexes
#
#  index_beta_signups_on_email  (email) UNIQUE
#  index_beta_signups_on_token  (token) UNIQUE
#
# An anonymous early-access lead. No account, user or creator: the token is a
# reusable placeholder locator for the survey page, never proof of identity.
class BetaSignup < ApplicationRecord
  MAX_EMAIL_LENGTH = 254
  INVALID_EMAIL = "Enter a valid work email."

  has_secure_token :token

  normalizes :email, with: -> { _1.strip.downcase }

  validate :email_is_valid

  # Saves the lead once per normalized email. The unique index on email is the
  # only guard: a concurrent or repeated submission loses the insert and gets
  # the first row back unchanged. Returns an unsaved record when invalid.
  def self.capture(email)
    create_or_find_by(email: email)
  end

  private

  # One message for blank, overlong and malformed input. Never truncate.
  def email_is_valid
    return if email.present? && email.length <= MAX_EMAIL_LENGTH && email.match?(URI::MailTo::EMAIL_REGEXP)

    errors.add(:email, INVALID_EMAIL)
  end
end
