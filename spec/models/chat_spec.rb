require "rails_helper"

# == Schema Information
#
# Table name: chats
# Database name: primary
#
#  id         :bigint           not null, primary key
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  model_id   :bigint
#  user_id    :bigint
#
# Indexes
#
#  index_chats_on_model_id  (model_id)
#  index_chats_on_user_id   (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (model_id => models.id)
#  fk_rails_...  (user_id => users.id)
#
RSpec.describe Chat, type: :model do
  fixtures :accounts, :users

  it "creates without a user" do
    chat = Chat.create!
    expect(chat).to be_persisted
  end
end
