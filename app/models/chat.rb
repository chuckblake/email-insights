# frozen_string_literal: true

# == Schema Information
#
# Table name: chats
# Database name: primary
#
#  id                :bigint           not null, primary key
#  cancelled         :boolean          default(FALSE), not null
#  claim_token       :string
#  claimed_until     :datetime
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  ruby_llm_model_id :bigint           not null
#  user_id           :bigint
#
# Indexes
#
#  index_chats_on_claimed_until      (claimed_until) WHERE (claim_token IS NOT NULL)
#  index_chats_on_ruby_llm_model_id  (ruby_llm_model_id)
#  index_chats_on_user_id            (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (ruby_llm_model_id => ruby_llm_models.id)
#  fk_rails_...  (user_id => users.id)
#
class Chat < ApplicationRecord
  acts_as_chat messages_foreign_key: :chat_id

  belongs_to :user, optional: true
end
