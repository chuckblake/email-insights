require "rails_helper"

RSpec.describe RegistrationMailer, type: :mailer do
  fixtures :accounts, :users

  describe "#welcome" do
    let(:user) { users(:regular_user) }
    let(:mail) { described_class.welcome(user) }

    it "sends to the user's email" do
      expect(mail.to).to eq([user.email_address])
    end

    it "has the correct subject" do
      expect(mail.subject).to eq("Welcome!")
    end
  end
end
