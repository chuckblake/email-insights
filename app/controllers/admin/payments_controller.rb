# frozen_string_literal: true

module Admin
  class PaymentsController < BaseController
    before_action :set_payment, only: [:show, :refund]

    def index
      @payments = Payment.includes(:account, :payer)
                         .order(created_at: :desc)
    end

    def show
    end

    def refund
      unless @payment.refundable?
        redirect_to admin_payment_path(@payment), alert: "This payment cannot be refunded (outside refund window)"
        return
      end

      begin
        # Process refund in Stripe first
        Stripe::Refund.create(payment_intent: @payment.stripe_payment_intent_id)

        # Then update local record
        @payment.process_refund!

        redirect_to admin_payment_path(@payment), notice: "Payment has been refunded successfully"
      rescue Stripe::StripeError => e
        redirect_to admin_payment_path(@payment), alert: "Refund failed: #{e.message}"
      end
    end

    private

    def set_payment
      @payment = Payment.find(params[:id])
    end
  end
end
