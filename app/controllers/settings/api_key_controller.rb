# frozen_string_literal: true

class Settings::ApiKeyController < Settings::BaseController
  def show
    @user = current_user
  end

  def create
    @user = current_user
    @raw_api_key = @user.generate_api_key!
    render :show
  end

  def destroy
    current_user.revoke_api_key!
    redirect_to settings_api_key_path, notice: "API key revoked."
  end
end
