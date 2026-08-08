# frozen_string_literal: true

module Admin
  module ComponentsHelper
    BADGE_VARIANTS = {
      green:  "admin-badge--green",
      blue:   "admin-badge--blue",
      red:    "admin-badge--red",
      yellow: "admin-badge--yellow",
      purple: "admin-badge--purple",
      gray:   "admin-badge--gray"
    }.freeze

    BADGE_AUTO_MAP = {
      "active" => :green, "completed" => :green, "paid" => :green, "success" => :green,
      "processing" => :blue, "in_progress" => :blue, "info" => :blue,
      "failed" => :red, "error" => :red, "rejected" => :red,
      "pending" => :yellow, "warning" => :yellow, "draft" => :yellow,
      "admin" => :purple, "superadmin" => :purple,
      "inactive" => :gray, "cancelled" => :gray, "free" => :gray, "member" => :gray
    }.freeze

    BUTTON_VARIANTS = {
      primary:   "admin-button--primary",
      secondary: "admin-button--secondary",
      danger:    "admin-button--danger"
    }.freeze

    BUTTON_SIZES = {
      sm: "admin-button--sm",
      md: "admin-button--md",
      lg: "admin-button--lg"
    }.freeze

    # Renders an .admin-card div with optional title and padding.
    # @param title [String, nil] optional card heading
    # @param padding [Boolean] whether to add p-6 (default: true)
    # @param opts [Hash] pass-through HTML attributes
    # @return [ActiveSupport::SafeBuffer]
    def admin_card(title: nil, padding: true, **opts, &block)
      css = class_names("admin-card", opts.delete(:class), ("p-6" if padding))
      content_tag(:div, **opts, class: css) do
        safe_join([
          (content_tag(:h3, title, class: "admin-card__title") if title),
          capture(&block)
        ].compact)
      end
    end

    # Renders an .admin-stat-card with label and value.
    # @param label [String] stat label text
    # @param value [String, Integer] stat value
    # @param icon [Symbol, nil] optional icon name from Admin::IconsHelper
    # @return [ActiveSupport::SafeBuffer]
    def admin_stat_card(label:, value:, icon: nil)
      content_tag(:div, class: "admin-stat-card") do
        safe_join([
          (admin_icon(icon, size: "w-6 h-6 text-gray-400 mb-2") if icon),
          content_tag(:p, label, class: "admin-stat-card__label"),
          content_tag(:p, value, class: "admin-stat-card__value")
        ].compact)
      end
    end

    # Renders an .admin-badge span with auto-detected or explicit color variant.
    # @param text [String] badge text
    # @param variant [Symbol, nil] explicit color variant (:green, :blue, :red, :yellow, :purple, :gray)
    # @return [ActiveSupport::SafeBuffer]
    def admin_badge(text, variant: nil)
      resolved = variant || BADGE_AUTO_MAP[text.to_s.downcase.strip] || :gray
      css = "admin-badge #{BADGE_VARIANTS[resolved]}"
      content_tag(:span, text, class: css)
    end

    # Renders a <button> tag with admin button classes.
    # @param text [String, nil] button text (ignored if block given)
    # @param variant [Symbol] :primary, :secondary, or :danger
    # @param size [Symbol] :sm, :md, or :lg
    # @param icon [Symbol, nil] optional icon name to prepend
    # @param opts [Hash] pass-through HTML attributes
    # @return [ActiveSupport::SafeBuffer]
    def admin_button(text = nil, variant: :primary, size: :md, icon: nil, **opts, &block)
      css = class_names("admin-button", BUTTON_VARIANTS[variant], BUTTON_SIZES[size], opts.delete(:class))
      content_tag(:button, type: "button", class: css, **opts) do
        if block_given?
          capture(&block)
        else
          safe_join([
            (admin_icon(icon, size: "w-4 h-4 mr-2") if icon),
            text
          ].compact)
        end
      end
    end

    # Renders an <a> tag with admin button classes.
    # @param text [String, nil] link text (ignored if block given)
    # @param url [String] link URL
    # @param variant [Symbol] :primary, :secondary, or :danger
    # @param size [Symbol] :sm, :md, or :lg
    # @param icon [Symbol, nil] optional icon name to prepend
    # @param opts [Hash] pass-through HTML attributes
    # @return [ActiveSupport::SafeBuffer]
    def admin_button_to(text = nil, url = nil, variant: :primary, size: :md, icon: nil, **opts, &block)
      css = class_names("admin-button", BUTTON_VARIANTS[variant], BUTTON_SIZES[size], opts.delete(:class))
      if block_given?
        link_to(url, class: css, **opts, &block)
      else
        link_to(url, class: css, **opts) do
          safe_join([
            (admin_icon(icon, size: "w-4 h-4 mr-2") if icon),
            text
          ].compact)
        end
      end
    end

    # Thin wrapper around the admin/shared/page_header partial.
    # @param title [String] page title
    # @param description [String, nil] page description
    # @param back_link [Hash, nil] optional back link ({label:, path:})
    # @return [ActiveSupport::SafeBuffer]
    def admin_page_header(title:, description: nil, back_link: nil, &block)
      content_for(:title, "#{title} - Admin")

      if block_given?
        render layout: "admin/shared/page_header",
               locals: { title: title, description: description, back_link: back_link },
               &block
      else
        render partial: "admin/shared/page_header",
               locals: { title: title, description: description, back_link: back_link }
      end
    end

    # Renders a <dl> with .admin-detail-list class.
    # @return [ActiveSupport::SafeBuffer]
    def admin_detail_list(&block)
      content_tag(:dl, class: "admin-detail-list", &block)
    end

    # Renders a detail item with label and value inside a <div>.
    # @param label [String] the dt label text
    # @param value [String, nil] the dd value text (ignored if block given)
    # @return [ActiveSupport::SafeBuffer]
    def admin_detail_item(label:, value: nil, &block)
      content_tag(:div) do
        dt = content_tag(:dt, label, class: "admin-detail-label")
        dd = if block_given?
               content_tag(:dd, class: "admin-detail-value", &block)
             else
               content_tag(:dd, value, class: "admin-detail-value")
             end
        safe_join([dt, dd])
      end
    end
  end
end
