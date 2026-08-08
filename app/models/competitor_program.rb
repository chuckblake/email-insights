# frozen_string_literal: true

# == Schema Information
#
# Table name: competitor_programs
# Database name: primary
#
#  id           :bigint           not null, primary key
#  active       :boolean          default(TRUE), not null
#  name         :string           not null
#  source_notes :text
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  account_id   :bigint           not null
#
# Indexes
#
#  index_competitor_programs_on_account_id           (account_id)
#  index_competitor_programs_on_account_id_and_name  (account_id,name) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#
class CompetitorProgram < ApplicationRecord
  belongs_to :account
  has_many :evidence_items, dependent: :restrict_with_error

  normalizes :name, with: -> { _1.strip }

  validates :name, presence: true, uniqueness: { scope: :account_id }

  scope :active, -> { where(active: true) }
end
