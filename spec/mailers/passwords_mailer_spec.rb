require "rails_helper"

RSpec.describe PasswordsMailer, type: :mailer do
  fixtures :accounts, :users

  describe "#reset" do
    let(:user) { users(:admin_user) }
    let(:mail) { described_class.reset(user) }

    it "sends to the user's email" do
      expect(mail.to).to eq([user.email_address])
    end

    it "has the correct subject" do
      expect(mail.subject).to eq("Reset your password")
    end

    it "includes a password reset URL in the body" do
      expect(mail.body.encoded).to include("password")
    end
  end
end
