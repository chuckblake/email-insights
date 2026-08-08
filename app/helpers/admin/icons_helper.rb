# frozen_string_literal: true

module Admin
  module IconsHelper
    TABLER_ICONS = {
      # Actions
      plus: "tabler-plus-outline",
      edit: "tabler-pencil-outline",
      delete: "tabler-trash-outline",
      view: "tabler-eye-outline",
      check: "tabler-check-outline",
      x: "tabler-x-outline",
      search: "tabler-search-outline",
      refresh: "tabler-refresh-outline",
      download: "tabler-download-outline",
      upload: "tabler-upload-outline",
      external: "tabler-external-link-outline",
      copy: "tabler-copy-outline",
      impersonate: "tabler-login-outline",
      logout: "tabler-logout-outline",

      # Navigation
      dashboard: "tabler-settings-outline",
      vcs: "tabler-building-outline",
      startups: "tabler-rocket-outline",
      users: "tabler-users-outline",
      accounts: "tabler-briefcase-outline",
      matches: "tabler-link-outline",
      queue: "tabler-stack-outline",
      payments: "tabler-credit-card-outline",
      coupons: "tabler-tag-outline",
      tag: "tabler-tag-outline",
      mailers: "tabler-mail-outline",
      jobs: "tabler-refresh-outline",
      promptengine: "tabler-bulb-outline",
      railspress: "tabler-article-outline",
      rubyllm: "tabler-chart-bar-outline",
      globe: "tabler-world-outline",

      # Chevrons
      chevron_left: "tabler-chevron-left-outline",
      chevron_right: "tabler-chevron-right-outline",
      chevron_up: "tabler-chevron-up-outline",
      chevron_down: "tabler-chevron-down-outline",
      chevrons_left: "tabler-chevrons-left-outline",

      # Status
      success: "tabler-circle-check-outline",
      error: "tabler-circle-x-outline",
      error_alert: "tabler-alert-circle-outline",
      warning: "tabler-alert-triangle-outline",
      info: "tabler-info-circle-outline",
      pending: "tabler-clock-outline",
      loading: "tabler-loader-outline",

      # Avatars/Entities
      user: "tabler-user-outline",
      building: "tabler-building-outline",
      startup: "tabler-rocket-outline",
      vc: "tabler-building-outline",

      # Content
      home: "tabler-home-outline",
      menu: "tabler-menu-outline",
      dots: "tabler-dots-outline",
      file: "tabler-file-outline",
      folder: "tabler-folder-outline",
      folder_open: "tabler-folder-open-outline",
      database: "tabler-database-outline",
      chart: "tabler-chart-bar-outline",
      chart_bar: "tabler-chart-bar-outline",
      target: "tabler-target-outline",
      star: "tabler-star-outline",
      bolt: "tabler-bolt-outline",
      lightning_bolt: "tabler-bolt-outline",
      sparkles: "tabler-sparkles-outline",
      document: "tabler-file-text-outline",
      clipboard: "tabler-clipboard-outline",
      send: "tabler-send-outline",
      briefcase: "tabler-briefcase-outline",
      calendar: "tabler-calendar-outline",
      lightbulb: "tabler-bulb-outline",
      check_circle: "tabler-circle-check-outline",
      code: "tabler-code-outline",
      settings: "tabler-adjustments-outline",
      calculator: "tabler-calculator-outline"
    }.freeze

    # Tabler icon renderer — called by icon() when @icon_theme is :tabler.
    # @param name [Symbol] icon name from TABLER_ICONS
    # @param size [String] Tailwind size classes (e.g., "w-5 h-5") or BEM class
    # @param css_class [String] additional CSS classes
    def render_tabler_icon(name, size: "w-5 h-5", css_class: nil, **)
      icon_class = TABLER_ICONS[name.to_sym]
      return "".html_safe unless icon_class

      classes = [icon_class, size, css_class].compact.join(" ")
      tag.span(class: classes)
    end

    # Backward-compat wrapper — prefer icon() for new code.
    def admin_icon(name, size: "w-5 h-5", extra_class: nil)
      icon(name, size: size, css_class: extra_class)
    end
  end
end
