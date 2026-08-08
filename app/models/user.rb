# frozen_string_literal: true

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
class User < ApplicationRecord
  has_secure_password

  include Searchable
  include Filterable
  include Sortable

  belongs_to :account, autosave: true
  has_many :sessions, dependent: :destroy
  has_many :connected_services, dependent: :destroy
  has_many :payments, foreign_key: :payer_id, dependent: :nullify
  has_many :user_consents, dependent: :destroy

  searchable_by :email_address, :first_name, :last_name
  filterable_by role: :enum, staff: :boolean, created_at: :date_range, confirmation: :scope
  sortable_by :id, :email_address, :role, :created_at,
    account_name: { join: :account, column: :name },
    default: { column: :created_at, direction: :desc }

  normalizes :email_address, with: -> { _1.strip.downcase }

  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :first_name, presence: true
  validates :last_name, presence: true

  # `role` carries product meaning (what the user IS in the app: e.g. admins
  # are blog authors). Operator access to staff surfaces — the admin panel,
  # impersonation, engine mounts behind AdminConstraint, paywall bypasses —
  # is gated by the separate `staff` boolean (`staff?`), never by role.
  # Integer values are stable; 0 was the removed (never-assigned) guest role.
  enum :role, { user: 1, admin: 2 }
  scope :authors, -> { admin }

  scope :filter_by_confirmation, ->(value) {
    case value
    when "confirmed" then where.not(confirmed_at: nil)
    when "unconfirmed" then where(confirmed_at: nil)
    else all
    end
  }

  generates_token_for :confirmation, expires_in: 24.hours do
    confirmed_at
  end

  # Magic login links: short-lived and effectively single-use. Logging in
  # creates a Session, which changes the payload and invalidates any
  # outstanding magic-link tokens.
  generates_token_for :magic_link, expires_in: 15.minutes do
    sessions.maximum(:created_at)&.to_i
  end

  generates_token_for :password_reset, expires_in: 4.hours do
    password_salt&.last(10)
  end

  before_create :set_global_uuid
  before_validation :create_default_account, on: :create, unless: :account_id?

  def self.create_with_account(attrs)
    new(attrs).tap(&:save)
  end

  def name
    "#{first_name} #{last_name}"
  end

  # OAuth authentication helpers
  def oauth_user?
    connected_services.exists?
  end

  def connected_provider_name
    service = connected_services.first
    return nil unless service

    case service.provider
    when "google_oauth2" then "Google"
    when "linkedin" then "LinkedIn"
    else service.provider.humanize
    end
  end

  def confirmed?
    confirmed_at.present?
  end

  def unconfirmed?
    !confirmed?
  end

  def confirm!
    update!(confirmed_at: Time.current)
  end

  def accept_consent(consent_type = :registration, request: nil)
    types = if consent_type == :registration
      UserConsent::REGISTRATION_CONSENT_TYPES
    else
      [consent_type]
    end

    types.map do |type|
      user_consents.create!(
        consent_type: type,
        status: :accepted,
        ip_address: request&.remote_ip,
        url: request&.original_url,
        user_agent: request&.user_agent
      )
    end
  end

  def consent_accepted?(consent_type = :terms_of_use)
    user_consents.accepted.for_type(consent_type).exists?
  end

  def latest_consent(consent_type = :terms_of_use)
    user_consents.accepted.for_type(consent_type).latest.first
  end

  def registration_consents_accepted?
    UserConsent::REGISTRATION_CONSENT_TYPES.all? { |type| consent_accepted?(type) }
  end

  # --- API key (bearer-token) authentication ---
  # Tokens look like "email_insights_<64 hex chars>". Only a SHA-256 digest is stored;
  # the raw token is shown once at generation. The indexed prefix (base + 8
  # random chars) narrows the lookup to one row before the digest comparison.
  #
  # SHA-256, NOT bcrypt: bcrypt silently truncates input past 72 BYTES, so with
  # a long app-name prefix the token's random tail stops being verified — a
  # tampered key would still authenticate. API keys are high-entropy (256 bits
  # of randomness), so a fast unsalted hash is the correct primitive; the
  # comparison is constant-time. Do NOT "upgrade" this back to bcrypt.
  API_KEY_PREFIX_BASE = "email_insights_"

  def generate_api_key!
    raw_token = "#{API_KEY_PREFIX_BASE}#{SecureRandom.hex(32)}"
    update!(
      api_key_prefix: raw_token[0, API_KEY_PREFIX_BASE.length + 8],
      api_key_digest: Digest::SHA256.hexdigest(raw_token),
      api_key_created_at: Time.current
    )
    raw_token
  end

  def self.find_by_api_key(token)
    return nil unless token.is_a?(String) && token.start_with?(API_KEY_PREFIX_BASE)
    user = find_by(api_key_prefix: token[0, API_KEY_PREFIX_BASE.length + 8])
    return nil unless user&.api_key_digest.present?

    digest = Digest::SHA256.hexdigest(token)
    ActiveSupport::SecurityUtils.fixed_length_secure_compare(digest, user.api_key_digest) ? user : nil
  end

  def revoke_api_key!
    update!(api_key_prefix: nil, api_key_digest: nil, api_key_created_at: nil)
  end

  def api_key? = api_key_digest.present?

  private

  def set_global_uuid
    self.global_uuid ||= SecureRandom.uuid
  end

  def create_default_account
    self.account = Account.new(name: email_address.to_s.split("@").first.presence || "New Account")
  end
end
