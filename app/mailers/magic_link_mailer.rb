# frozen_string_literal: true

class MagicLinkMailer < ApplicationMailer
  def login_link(user)
    @user = user
    @token = user.generate_token_for(:magic_link)
    @url = magic_login_session_url(token: @token)

    mail to: user.email_address, subject: "Your login link"
  end
end
