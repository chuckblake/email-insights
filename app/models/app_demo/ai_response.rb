# frozen_string_literal: true

# == Schema Information
#
# Table name: app_demo_ai_responses
# Database name: primary
#
#  id            :bigint           not null, primary key
#  duration_ms   :integer
#  error_message :text
#  method_name   :string           not null
#  model         :string
#  prompt_label  :string
#  prompt_text   :text             not null
#  response_text :text
#  status        :string           default("pending")
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#
class AppDemo::AiResponse < ApplicationRecord
  self.table_name = "app_demo_ai_responses"

  # METHODS map to the demo AI cards. "prompt_engine" is historical naming:
  # its DEFAULT path now renders the repo prompt
  # app/prompts/app_demo/greeting.text.erb via Ai::Prompt (canonical); an
  # explicit non-default slug still routes through PromptEngine (optional).
  # See AppDemo::AiAskJob#run_prompt_engine and app/prompts/README.md.
  METHODS = %w[simple_ask prompt_object prompt_engine].freeze
  STATUSES = %w[pending processing completed failed].freeze

  validates :method_name, presence: true, inclusion: { in: METHODS }
  validates :prompt_text, presence: true
  validates :status, inclusion: { in: STATUSES }

  scope :recent, -> { order(created_at: :desc).limit(20) }

  # Manual broadcasts via AiAskJob — no automatic broadcasts here
  # (Turbo's default partial convention doesn't match our custom partial path)

  def completed? = status == "completed"
  def failed? = status == "failed"
  def processing? = status == "processing"
end
