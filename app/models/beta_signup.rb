# frozen_string_literal: true

# == Schema Information
#
# Table name: beta_signups
# Database name: primary
#
#  id                  :bigint           not null, primary key
#  conversation_opt_in :boolean
#  email               :string           not null
#  frustration         :text
#  monthly_time_key    :string
#  product_key         :string
#  product_other       :string
#  role_key            :string
#  role_other          :string
#  survey_completed_at :datetime
#  token               :string           not null
#  workaround_keys     :string           default([]), is an Array
#  workaround_other    :string
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#
# Indexes
#
#  index_beta_signups_on_email  (email) UNIQUE
#  index_beta_signups_on_token  (token) UNIQUE
#
# An anonymous early-access lead. No account, user or creator: the token is a
# reusable locator for the survey page, never proof of identity.
class BetaSignup < ApplicationRecord
  MAX_EMAIL_LENGTH = 254
  INVALID_EMAIL = "Enter a valid work email."

  SURVEY_OPTIONS = {
    role_key: {
      "single_company" => "I manage email marketing for a single company.",
      "team_lead" => "I lead a marketing or lifecycle marketing team.",
      "agency" => "I manage email marketing for multiple clients at an agency.",
      "freelance" => "I'm a freelance email marketer or consultant.",
      "founder" => "I'm a founder or business owner managing my own marketing.",
      "technical" => "I'm an email designer, developer or technical specialist.",
      "other" => "Other — please specify."
    }.freeze,
    workaround_keys: {
      "manual" => "Manually, using spreadsheets, screenshots or test accounts.",
      "platform" => "Using functionality built into my email marketing platform.",
      "paid_tool" => "Using a separate paid tool.",
      "ai" => "Using AI tools like ChatGPT or Claude.",
      "colleague" => "Relying on a colleague, consultant or agency.",
      "reactive" => "I deal with it when something goes wrong.",
      "no_solution" => "I haven't found a good solution.",
      "other" => "Other — please specify."
    }.freeze,
    monthly_time_key: {
      "under_1" => "Less than 1 hour",
      "hours_1_3" => "1–3 hours",
      "hours_4_8" => "4–8 hours",
      "hours_9_20" => "9–20 hours",
      "over_20" => "More than 20 hours",
      "not_addressed" => "We don't currently address it.",
      "unsure" => "I'm not sure."
    }.freeze,
    product_key: {
      "prospecting" => "Agency prospecting — Find opportunities in a brand’s emails and draft a pitch for my agency.",
      "competitive_intelligence" => "Competitive intelligence — Track my competitors' emails, promotions, offers and sending frequency.",
      "journey_research" => "Customer journey research — See exactly how other companies handle welcome sequences, abandoned carts and post-purchase emails.",
      "email_monitoring" => "Email monitoring — Alert me when my own automated emails stop working, arrive late or contain errors.",
      "quality_assurance" => "Email quality assurance — Check my emails for broken links, rendering problems, authentication issues and other technical errors.",
      "recommendations" => "Campaign recommendations — Analyze my email marketing and recommend specific improvements and experiments.",
      "benchmarking" => "Performance benchmarking — Help me understand how my email program compares with similar companies.",
      "none" => "None of these.",
      "other" => "Something else — please specify."
    }.freeze
  }.freeze

  SPECIFY_FIELDS = { role_other: :role_key, workaround_other: :workaround_keys, product_other: :product_key }.freeze
  SURVEY_FIELDS = (SURVEY_OPTIONS.keys + SPECIFY_FIELDS.keys + [:frustration]).freeze
  MISSING_ANSWER = "Select an answer."
  INVALID_ANSWER = "Select a valid answer."

  has_secure_token :token

  normalizes :email, with: -> { _1.strip.downcase }

  validate :email_is_valid

  # Saves the lead once per normalized email. The unique index on email is the
  # only guard: a concurrent or repeated submission loses the insert and gets
  # the first row back unchanged. Returns an unsaved record when invalid.
  def self.capture(email)
    create_or_find_by(email: email)
  end

  def self.survey_options = SURVEY_OPTIONS

  def submit_survey(attributes)
    with_current_signup do
      next true if survey_completed_at?

      input = attributes.is_a?(Hash) ? attributes.with_indifferent_access.slice(*SURVEY_FIELDS) : {}
      read_choices(input)
      read_text(input)
      next false if errors.any?

      SPECIFY_FIELDS.each_key { |field| self[field] = nil unless specified?(field) }
      self.survey_completed_at = Time.current
      save!
    end
  end

  def save_conversation(answer)
    with_current_signup do
      next true unless conversation_opt_in.nil?

      if survey_completed_at.nil?
        errors.add(:base, "Complete the survey first.")
      elsif ![true, false].include?(answer)
        errors.add(:conversation_opt_in, INVALID_ANSWER)
      else
        next update!(conversation_opt_in: answer)
      end
      false
    end
  end

  private

  # Reload inside the transaction even for a retry with unsaved invalid form
  # values. Serialize both steps on the same row before testing completion.
  def with_current_signup
    self.class.transaction(requires_new: true) do
      reload(lock: true)
      errors.clear
      yield
    end
  end

  # Check shapes before Active Record can coerce a number or nested object.
  def read_choices(input)
    SURVEY_OPTIONS.each do |field, options|
      value = input[field]
      if field == :workaround_keys
        value = [] if value.nil?
        unless value.is_a?(Array) && value.all?(String)
          errors.add(field, INVALID_ANSWER)
          next
        end
        value = value.reject(&:blank?).uniq
      elsif !value.nil? && !value.is_a?(String)
        errors.add(field, INVALID_ANSWER)
        next
      end

      self[field] = value
      if value.blank?
        errors.add(field, MISSING_ANSWER)
      elsif Array(value).any? { |choice| !options.key?(choice) }
        errors.add(field, INVALID_ANSWER)
      end
    end
  end

  def read_text(input)
    (SPECIFY_FIELDS.keys + [:frustration]).each do |field|
      value = input[field]
      unless value.nil? || value.is_a?(String)
        errors.add(field, INVALID_ANSWER)
        next
      end

      self[field] = value
      if field == :frustration
        errors.add(field, "Use at most 2,000 characters.") if value.to_s.length > 2_000
      elsif specified?(field)
        errors.add(field, "Please specify.") if value.blank?
        errors.add(field, "Use at most 200 characters.") if value.to_s.length > 200
      end
    end
  end

  def specified?(field)
    Array(self[SPECIFY_FIELDS.fetch(field)]).include?("other")
  end

  # One message for blank, overlong and malformed input. Never truncate.
  def email_is_valid
    return if email.present? && email.length <= MAX_EMAIL_LENGTH && email.match?(URI::MailTo::EMAIL_REGEXP)

    errors.add(:email, INVALID_EMAIL)
  end
end
