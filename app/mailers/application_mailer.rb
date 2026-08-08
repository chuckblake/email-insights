# frozen_string_literal: true

class ApplicationMailer < ActionMailer::Base
  default from: "noreply@emailinsights.com",
          reply_to: "support@emailinsights.com"

  layout "mailer"
end
