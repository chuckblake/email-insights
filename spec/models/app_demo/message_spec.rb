require "rails_helper"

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
RSpec.describe AppDemo::Message, type: :model do
  fixtures :app_demo_messages

  describe "validations" do
    it "requires content" do
      message = AppDemo::Message.new(content: nil, author: "test")
      expect(message).not_to be_valid
      expect(message.errors[:content]).to include("can't be blank")
    end

    it "requires author" do
      message = AppDemo::Message.new(content: "hello", author: nil)
      expect(message).not_to be_valid
      expect(message.errors[:author]).to include("can't be blank")
    end

    it "limits content to 280 characters" do
      message = AppDemo::Message.new(content: "x" * 281, author: "test")
      expect(message).not_to be_valid
      expect(message.errors[:content]).to include(/too long/)
    end
  end

  describe "status" do
    it "defaults to active" do
      message = AppDemo::Message.new
      expect(message.status).to eq("active")
    end

    it "validates status inclusion" do
      message = AppDemo::Message.new(content: "hi", author: "test", status: "bogus")
      expect(message).not_to be_valid
    end
  end
end
