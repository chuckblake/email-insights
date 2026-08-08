# frozen_string_literal: true

# Helper methods for generating consistent admin filter field HTML.
# Used inside per-resource _filters.html.erb partials.
module Admin::FilterHelper
  DATE_RANGE_OPTIONS = {
    "Any time" => "",
    "Today" => "today",
    "This week" => "week",
    "This month" => "month",
    "This quarter" => "quarter"
  }.freeze

  # Checkbox group for multi-select enum/array filters
  # @param label [String] display label
  # @param param_name [Symbol] the param key (e.g., :roles)
  # @param options [Array, Hash] values — Array for same label/value, Hash for { "Label" => "value" }
  def admin_filter_checkboxes(label, param_name, options)
    current_values = Array(params[param_name]).reject(&:blank?)

    normalized = if options.is_a?(Hash)
      options.map { |display, value| [display, value.to_s] }
    else
      options.map { |v| [v.to_s.humanize, v.to_s] }
    end

    content_tag(:div, class: "mb-5") do
      label_tag = content_tag(:label, label, class: "block text-xs font-semibold text-gray-500 uppercase tracking-wide mb-2")
      checks = normalized.map do |display, value|
        checked = current_values.include?(value)
        content_tag(:label, class: "flex items-center gap-2.5 cursor-pointer group") do
          check_box_tag("#{param_name}[]", value, checked,
            class: "h-4 w-4 text-blue-600 border-gray-300 rounded focus:ring-blue-500",
            data: { action: "change->autosubmit#submit" }) +
          content_tag(:span, display, class: "text-sm text-gray-600 group-hover:text-gray-900")
        end
      end.join.html_safe
      label_tag + content_tag(:div, checks, class: "space-y-2")
    end
  end

  # Select dropdown for single-value filters
  # @param label [String] display label
  # @param param_name [Symbol] the param key (e.g., :date_range)
  # @param options [Hash] { "Display" => "value" }
  def admin_filter_select(label, param_name, options = DATE_RANGE_OPTIONS)
    current_value = params[param_name]

    content_tag(:div, class: "mb-5") do
      label_tag = content_tag(:label, label, class: "block text-xs font-semibold text-gray-500 uppercase tracking-wide mb-1.5")
      select = select_tag(param_name,
        options_for_select(options, current_value),
        class: "w-full border border-gray-200 rounded-lg text-sm py-2 px-3 text-gray-600",
        data: { action: "change->autosubmit#submit" })
      label_tag + select
    end
  end

  # Single checkbox toggle for boolean filters
  # @param label [String] display label
  # @param param_name [Symbol] the param key (e.g., :paid)
  def admin_filter_toggle(label, param_name)
    checked = params[param_name].present?

    content_tag(:div, class: "mb-5") do
      content_tag(:label, class: "flex items-center gap-2.5 cursor-pointer group") do
        check_box_tag(param_name, "true", checked,
          class: "h-4 w-4 text-blue-600 border-gray-300 rounded focus:ring-blue-500",
          data: { action: "change->autosubmit#submit" }) +
        content_tag(:span, label, class: "text-sm text-gray-600 group-hover:text-gray-900")
      end
    end
  end

  # Active filter badges with remove links
  # @param filter_keys [Array<Symbol>] param keys to check
  # @param clear_path [String] URL to reset all filters
  def admin_active_filters(filter_keys, clear_path:)
    active = filter_keys.flat_map do |key|
      values = Array(params[key]).reject(&:blank?)
      values.map { |v| { key: key, value: v, label: "#{key.to_s.humanize}: #{v.humanize}" } }
    end

    return nil if active.empty?

    content_tag(:div, class: "flex items-center gap-2 mb-4 flex-wrap") do
      badges = active.map do |filter|
        without = request.query_parameters.deep_dup
        remaining = Array(without[filter[:key].to_s]) - [filter[:value]]
        remaining.empty? ? without.delete(filter[:key].to_s) : without[filter[:key].to_s] = remaining

        link_to url_for(without), class: "inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-medium bg-blue-50 text-blue-700 hover:bg-blue-100 transition-colors" do
          concat filter[:label]
          concat content_tag(:svg, content_tag(:path, nil, "stroke-linecap": "round", "stroke-linejoin": "round", "stroke-width": "2", d: "M6 18L18 6M6 6l12 12"),
            class: "w-3 h-3", fill: "none", stroke: "currentColor", viewBox: "0 0 24 24")
        end
      end.join.html_safe

      clear = link_to("Clear all", clear_path, class: "text-xs text-gray-400 hover:text-gray-600 ml-1")
      badges + clear
    end
  end
end
