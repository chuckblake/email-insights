require "rails_helper"

RSpec.describe MagicLinkMailer, type: :mailer do
  fixtures :accounts, :users

  describe "#login_link" do
    let(:user) { users(:admin_user) }
    let(:mail) { described_class.login_link(user) }

    it "sends to the user's email" do
      expect(mail.to).to eq([user.email_address])
    end

    it "has the correct subject" do
      expect(mail.subject).to eq("Your login link")
    end

    it "includes a magic login URL in the body" do
      expect(mail.body.encoded).to include("magic_login")
    end

    it "mentions the 15-minute expiry" do
      expect(mail.body.encoded).to include("15 minutes")
    end
  end
end
