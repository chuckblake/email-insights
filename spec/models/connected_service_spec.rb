require "rails_helper"

# == Schema Information
#
# Table name: connected_services
# Database name: primary
#
#  id         :bigint           not null, primary key
#  data       :json
#  provider   :string           not null
#  uid        :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_connected_services_on_provider_and_uid  (provider,uid) UNIQUE
#  index_connected_services_on_user_id           (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
RSpec.describe ConnectedService, type: :model do
  fixtures :users, :connected_services

  describe "validations" do
    it "requires a provider" do
      service = ConnectedService.new(provider: nil)
      expect(service).not_to be_valid
      expect(service.errors[:provider]).to include("can't be blank")
    end

    it "requires a uid" do
      service = ConnectedService.new(uid: nil)
      expect(service).not_to be_valid
      expect(service.errors[:uid]).to include("can't be blank")
    end

    it "enforces uniqueness of uid scoped to provider" do
      existing = connected_services(:google_connection)
      duplicate = ConnectedService.new(
        provider: existing.provider,
        uid: existing.uid,
        user: users(:admin_user)
      )
      expect(duplicate).not_to be_valid
    end
  end
end
