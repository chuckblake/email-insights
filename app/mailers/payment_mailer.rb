# frozen_string_literal: true

class PaymentMailer < ApplicationMailer
  def confirmation(payment)
    @payment = payment
    @user = payment.payer
    @preheader_text = "Your subscription is now active"
    @email_title = "Payment Confirmed"
    @show_unsubscribe = false

    mail(
      to: @user.email_address,
      subject: "Payment Confirmed - EmailInsights"
    )
  end

  def refund_confirmation(payment)
    @payment = payment
    @user = payment.payer
    @preheader_text = "Your refund has been processed"
    @email_title = "Refund Processed"
    @show_unsubscribe = false

    mail(
      to: @user.email_address,
      subject: "Refund Processed - EmailInsights"
    )
  end
end
