# frozen_string_literal: true

module AdminMenuHelper
  def show_admin_menu?
    Current.true_user&.staff?
  end

  # Override in your app for page-specific admin menu contexts.
  def admin_menu_context_url
    admin_menu_default_path
  end
end
