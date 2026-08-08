# frozen_string_literal: true

class Settings::GeneralController < Settings::BaseController
  def show
    @user = current_user
  end

  def update
    @user = current_user
    if @user.update(general_params)
      redirect_to settings_general_path, notice: "Profile updated successfully."
    else
      render :show, status: :unprocessable_content
    end
  end

  private

  def general_params
    params.require(:user).permit(:first_name, :last_name)
  end
end
