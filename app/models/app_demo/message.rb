# frozen_string_literal: true

# == Schema Information
#
# Table name: app_demo_messages
# Database name: primary
#
#  id         :bigint           not null, primary key
#  author     :string           not null
#  content    :text             not null
#  status     :string           default("active"), not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
class AppDemo::Message < ApplicationRecord
  self.table_name = "app_demo_messages"

  STATUSES = %w[active pending failed archived].freeze

  include Sortable

  broadcasts_to ->(message) { :app_demo_messages },
               partial: "app_demo/streams/message"

  validates :content, presence: true, length: { maximum: 280 }
  validates :author, presence: true
  validates :status, inclusion: { in: STATUSES }

  sortable_by :id, :content, :author, :status, :created_at,
    default: { column: :created_at, direction: :desc }
end
