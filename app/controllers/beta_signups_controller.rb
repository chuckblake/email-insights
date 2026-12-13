# frozen_string_literal: true

class BetaSignupsController < ApplicationController
  layout "publication"
  allow_unauthenticated_access

  TOO_MANY_ATTEMPTS = "Too many attempts. Please try again later."

  # Counts every POST (valid, invalid and duplicate) per IP. The shared
  # rate_limit_exceeded handler redirects, so the form gets its own 429.
  rate_limit to: 10, within: 1.minute, only: :create, with: :too_many_attempts

  def create
    @beta_signup = BetaSignup.capture(submitted_email)

    if @beta_signup.persisted?
      redirect_to survey_beta_signup_path(@beta_signup.token), status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  # Placeholder for the EMA-19 survey. The token only locates the row.
  # An unknown token gets an empty 404 rather than a raised RecordNotFound,
  # whose local debug page would echo request and source context.
  def survey
    head :not_found unless BetaSignup.exists?(token: params[:token])
  end

  private

  # Only the email is accepted. A missing or malformed beta_signup parameter
  # is a blank email, so it gets the 422 form rather than a 400.
  def submitted_email
    signup = params[:beta_signup]
    signup.permit(:email)[:email] if signup.respond_to?(:permit)
  end

  def too_many_attempts
    @beta_signup = BetaSignup.new(email: submitted_email)
    render :new, status: :too_many_requests, locals: { notice_text: TOO_MANY_ATTEMPTS }
  end
end
