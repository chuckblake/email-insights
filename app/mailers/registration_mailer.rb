# frozen_string_literal: true

class RegistrationMailer < ApplicationMailer
  def welcome(user)
    @user = user
    mail to: user.email_address, subject: "Welcome!"
  end
end
