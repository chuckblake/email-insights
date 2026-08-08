# frozen_string_literal: true

# == Schema Information
#
# Table name: evidence_items
# Database name: primary
#
#  id                    :bigint           not null, primary key
#  captured_at           :datetime         not null
#  collection_method     :integer          not null
#  comparison_url        :string
#  observation           :text             not null
#  retained_until        :date
#  source_url            :string           not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  account_id            :bigint           not null
#  competitor_program_id :bigint           not null
#
# Indexes
#
#  index_evidence_items_on_account_id                  (account_id)
#  index_evidence_items_on_account_id_and_captured_at  (account_id,captured_at)
#  index_evidence_items_on_competitor_program_id       (competitor_program_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#  fk_rails_...  (competitor_program_id => competitor_programs.id)
#
class EvidenceItem < ApplicationRecord
  belongs_to :account
  belongs_to :competitor_program
  has_many :weekly_review_evidences, dependent: :restrict_with_error
  has_many :weekly_reviews, through: :weekly_review_evidences
  has_many :candidate_evidences, dependent: :restrict_with_error
  has_many :experiment_candidates, through: :candidate_evidences

  enum :collection_method, {
    customer_forward: 0,
    public_archive: 1,
    research_panel: 2,
    manual_opt_in: 3
  }, prefix: true

  validates :source_url, :captured_at, :observation, presence: true
  validate :source_url_is_http
  validate :comparison_url_is_http
  validate :competitor_program_matches_account

  private

  def source_url_is_http
    validate_http_url(:source_url)
  end

  def comparison_url_is_http
    validate_http_url(:comparison_url) if comparison_url.present?
  end

  def validate_http_url(attribute)
    uri = URI.parse(public_send(attribute))
    return if uri.is_a?(URI::HTTP) && uri.host.present?

    errors.add(attribute, "must be an HTTP or HTTPS URL")
  rescue URI::InvalidURIError
    errors.add(attribute, "must be an HTTP or HTTPS URL")
  end

  def competitor_program_matches_account
    return if competitor_program.nil? || account.nil? || competitor_program.account_id == account_id

    errors.add(:competitor_program, "must belong to the same account")
  end
end
