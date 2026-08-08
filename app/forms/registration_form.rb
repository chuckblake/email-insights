# frozen_string_literal: true

# Form object for the public registration flow. Atomically creates an Account
# + User and — when the app is invite-only — consumes a single-use invite code
# in one transaction. If any step fails, the transaction rolls back and no
# records are persisted.
#
# Pattern: ActiveModel::Model + ActiveModel::Attributes, transaction-wrapped
# #save, attr_reader for created records, boolean return.
class RegistrationForm
  include ActiveModel::Model
  include ActiveModel::Attributes

  attribute :first_name, :string
  attribute :last_name, :string
  attribute :email_address, :string
  attribute :password, :string
  attribute :password_confirmation, :string
  attribute :invite_code, :string

  validates :email_address, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :first_name, presence: true
  validates :last_name, presence: true
  validates :password, presence: true, length: { minimum: 8 }
  validates :password_confirmation, presence: true
  validates :invite_code, presence: true, if: :invite_required?

  attr_reader :user, :account

  def self.invite_required?
    Rails.application.config.registrations_invite_only
  end

  def save
    return false unless valid?

    ActiveRecord::Base.transaction do
      code = nil
      if invite_required?
        code = InviteCode.find_by(code: invite_code)

        unless code&.redeemable?
          errors.add(:invite_code, "is invalid or has already been used")
          raise ActiveRecord::Rollback
        end
      end

      @user = User.create_with_account(
        email_address: email_address,
        password: password,
        password_confirmation: password_confirmation,
        first_name: first_name,
        last_name: last_name
      )

      unless @user.persisted?
        @user.errors.full_messages.each { |m| errors.add(:base, m) }
        raise ActiveRecord::Rollback
      end

      if code && !code.redeem!(user: @user)
        errors.add(:invite_code, "was just used by someone else")
        raise ActiveRecord::Rollback
      end

      @account = @user.account
    end

    errors.empty?
  end

  # ActiveModel needs this for form helpers when there's no backing record.
  def persisted? = false

  private

  def invite_required? = self.class.invite_required?
end
