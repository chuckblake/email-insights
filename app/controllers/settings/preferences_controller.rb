# frozen_string_literal: true

class Settings::PreferencesController < Settings::BaseController
  def show
    @user = current_user
  end

  def update
    # TODO: Implement preference updates (e.g., marketing opt-in, notification settings)
    redirect_to settings_preferences_path, notice: "Preferences updated."
  end
end
