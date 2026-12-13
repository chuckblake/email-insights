# frozen_string_literal: true

class BetaSignupsController < ApplicationController
  layout "publication"
  allow_unauthenticated_access
  before_action :find_signup, except: :create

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

  def survey
  end

  def submit_survey
    # Retain malformed values for the model's field-specific shape errors.
    input = signup_input
    answers = BetaSignup::SURVEY_FIELDS.index_with { |key| input[key] }
    finish_step(@beta_signup.submit_survey(answers))
  end

  def conversation
    value = signup_input.fetch(:conversation_opt_in, "0")
    answer = { "0" => false, "1" => true }.fetch(value, nil)
    saved = @beta_signup.save_conversation(answer)
    finish_step(saved || !@beta_signup.survey_completed_at?)
  end

  private

  def find_signup
    @beta_signup = BetaSignup.find_by(token: params[:token])
    head :not_found unless @beta_signup
  end

  def signup_input
    input = params[:beta_signup]
    input.is_a?(ActionController::Parameters) ? input : {}
  end

  def finish_step(success)
    if success
      redirect_to survey_beta_signup_path(@beta_signup.token), status: :see_other
    else
      render :survey, status: :unprocessable_content
    end
  end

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
