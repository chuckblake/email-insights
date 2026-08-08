# frozen_string_literal: true

class Settings::PasswordController < Settings::BaseController
  def show
    @user = current_user
  end

  def update
    @user = current_user

    # Only require current password for non-OAuth users
    if !@user.oauth_user? && params[:current_password].present?
      unless @user.authenticate(params[:current_password])
        @user.errors.add(:current_password, "is incorrect")
        return render :show, status: :unprocessable_content
      end
    end

    if @user.update(password_params)
      redirect_to settings_password_path, notice: "Password updated successfully."
    else
      render :show, status: :unprocessable_content
    end
  end

  private

  def password_params
    params.require(:user).permit(:password, :password_confirmation)
  end
end
