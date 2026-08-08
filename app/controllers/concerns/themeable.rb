# frozen_string_literal: true

# Sets the icon theme for the icon() dispatcher in IconsHelper.
#
# Usage:
#   class Admin::BaseController < ApplicationController
#     set_icon_theme :tabler
#   end
#
module Themeable
  extend ActiveSupport::Concern

  included do
    helper_method :icon_theme
  end

  class_methods do
    def set_icon_theme(theme)
      before_action { @icon_theme = theme }
    end
  end

  def icon_theme
    @icon_theme || :svg
  end
end
