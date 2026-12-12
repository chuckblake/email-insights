# frozen_string_literal: true

class RegistrationsController < ApplicationController
  layout "publication"
  require_unauthenticated_access
  before_action :require_open_registrations

  rate_limit to: 10, within: 15.minutes, only: :create, with: :rate_limit_exceeded

  def new
    @form = RegistrationForm.new
  end

  def create
    @form = RegistrationForm.new(form_params)

    if @form.save
      @form.user.accept_consent(:registration, request: request)
      RegistrationMailer.welcome(@form.user).deliver_later
      start_new_session_for(@form.user)
      redirect_to after_authentication_url, notice: "Account created successfully."
    else
      render :new, status: :unprocessable_content
    end
  end

  private

  # Sign-up is paused (config/initializers/registrations.rb). GET/HEAD show an
  # honest coming-soon page; the form POST bounces to sign-in. Checked as
  # request.post? (not get?) because HEAD routes like GET but get? is false.
  def require_open_registrations
    return if Rails.application.config.registrations_open

    if request.post?
      redirect_to new_session_path, alert: "Sign-ups are coming soon."
    else
      render :coming_soon, status: :ok
    end
  end

  def form_params
    params.require(:registration_form).permit(
      :first_name, :last_name, :email_address,
      :password, :password_confirmation, :invite_code
    )
  end
end
