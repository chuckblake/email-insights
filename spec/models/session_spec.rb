require "rails_helper"

# == Schema Information
#
# Table name: sessions
# Database name: primary
#
#  id         :bigint           not null, primary key
#  ip_address :string
#  user_agent :string
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_sessions_on_user_id  (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
RSpec.describe Session, type: :model do
  fixtures :users

  describe "creation" do
    it "records ip_address and user_agent" do
      Current.ip_address = "192.168.1.1"
      Current.user_agent = "Test Browser"

      session = users(:admin_user).sessions.create!
      expect(session.ip_address).to eq("192.168.1.1")
      expect(session.user_agent).to eq("Test Browser")
    end
  end
end
