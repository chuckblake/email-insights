# frozen_string_literal: true

class PasswordsMailer < ApplicationMailer
  def reset(user)
    @user = user
    @token = user.generate_token_for(:password_reset)
    @url = edit_password_url(token: @token)

    mail to: user.email_address, subject: "Reset your password"
  end
end
