# frozen_string_literal: true

class Settings::AccountController < Settings::BaseController
  def show
    @user = current_user
    @account = current_user.account
  end

  def update
    @user = current_user
    @account = current_user.account
    if @account&.update(account_params)
      redirect_to settings_account_path, notice: "Account updated successfully."
    else
      render :show, status: :unprocessable_content
    end
  end

  private

  def account_params
    params.require(:account).permit(:name)
  end
end
