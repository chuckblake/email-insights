# frozen_string_literal: true

module Admin
  module TablesHelper
    # Action button for table rows (view, edit, delete, etc.)
    # @param path [String] link URL
    # @param icon_name [Symbol] icon name from TABLER_ICONS
    # @param color [Symbol] :blue, :yellow, :red, :green
    # @param method [Symbol, nil] HTTP method (:delete triggers button_to)
    # @param confirm [String, nil] confirmation message for destructive actions
    # @param title [String, nil] tooltip text
    # @param turbo_frame [String, nil] turbo frame target
    def admin_action_button(path, icon:, color: :blue, method: nil, confirm: nil, title: nil, turbo_frame: nil)
      colors = {
        blue: "text-blue-600 hover:text-blue-800",
        yellow: "text-yellow-600 hover:text-yellow-800",
        red: "text-red-600 hover:text-red-800",
        green: "text-green-600 hover:text-green-800"
      }

      icon_span = icon(icon, size: "w-5 h-5")

      if method == :delete
        data = { turbo_confirm: confirm }
        data[:turbo_frame] = turbo_frame if turbo_frame
        button_to path, method: :delete, data: data,
                  class: "cursor-pointer #{colors[color]}", title: title do
          icon_span
        end
      else
        data = {}
        data[:turbo_frame] = turbo_frame if turbo_frame
        data[:turbo] = false if icon == :impersonate
        link_to path, class: colors[color], title: title, data: data.presence do
          icon_span
        end
      end
    end
  end
end
