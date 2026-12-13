# == Schema Information
#
# Table name: messages
# Database name: primary
#
#  id                 :bigint           not null, primary key
#  cache_ttl          :string
#  cache_until_here   :boolean          default(FALSE), not null
#  citations          :jsonb
#  content            :text
#  continuation       :text
#  finish_reason      :string
#  phase              :string
#  raw_content        :jsonb
#  raw_reasoning      :jsonb
#  role               :string           not null
#  server_tool_calls  :jsonb
#  thinking_signature :text
#  thinking_text      :text
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  chat_id            :bigint           not null
#
# Indexes
#
#  index_messages_on_chat_id  (chat_id)
#
# Foreign Keys
#
#  fk_rails_...  (chat_id => chats.id)
#
class Message < ApplicationRecord
  acts_as_message
end
