# frozen_string_literal: true

# Unified icon dispatcher.
#
# Renders icons using the current theme's renderer. The theme is set by the
# controller via @icon_theme (defaults to :svg). Each theme provides a
# render method: render_svg_icon, render_tabler_icon, etc.
#
# Usage:
#   icon(:search)
#   icon(:edit, size: "w-4 h-4")
#   icon(:delete, css_class: "text-destructive")
#
module IconsHelper
  SVGS = {
    chevron_up: <<~SVG.strip,
      <path stroke-linecap="round" stroke-linejoin="round" d="M4.5 15.75l7.5-7.5 7.5 7.5"/>
    SVG
    chevron_down: <<~SVG.strip,
      <path stroke-linecap="round" stroke-linejoin="round" d="M19.5 8.25l-7.5 7.5-7.5-7.5"/>
    SVG
    document: <<~SVG.strip,
      <path stroke-linecap="round" stroke-linejoin="round" d="M19.5 14.25v-2.625a3.375 3.375 0 00-3.375-3.375h-1.5A1.125 1.125 0 0113.5 7.125v-1.5a3.375 3.375 0 00-3.375-3.375H8.25m2.25 0H5.625c-.621 0-1.125.504-1.125 1.125v17.25c0 .621.504 1.125 1.125 1.125h12.75c.621 0 1.125-.504 1.125-1.125V11.25a9 9 0 00-9-9z"/>
    SVG
    inbox: <<~SVG.strip
      <path stroke-linecap="round" stroke-linejoin="round" d="M2.25 13.5h3.86a2.25 2.25 0 012.012 1.244l.256.512a2.25 2.25 0 002.013 1.244h3.218a2.25 2.25 0 002.013-1.244l.256-.512a2.25 2.25 0 012.013-1.244h3.859M12 3v8.25m0 0l-3-3m3 3l3-3"/>
    SVG
  }.freeze

  # Unified icon dispatcher — delegates to the current theme's renderer.
  # Reads icon_theme from the Themeable concern (defaults to :svg).
  def icon(name, **opts)
    send(:"render_#{icon_theme}_icon", name, **opts)
  end

  # Backward-compat wrapper — prefer icon() for new code.
  def svg_icon(name, size: 24, css_class: nil)
    render_svg_icon(name, size: size, css_class: css_class)
  end

  private

  # Render an inline SVG icon.
  # @param name [Symbol] icon name from SVGS
  # @param size [Integer] pixel size (default 24)
  # @param css_class [String] additional CSS classes
  # @return [ActiveSupport::SafeBuffer] inline SVG element
  def render_svg_icon(name, size: 24, css_class: nil, **)
    svg_content = SVGS[name.to_sym]
    return "".html_safe unless svg_content

    classes = ["inline-block shrink-0", css_class].compact.join(" ")

    tag.svg(
      svg_content.html_safe,
      xmlns: "http://www.w3.org/2000/svg",
      fill: "none",
      viewBox: "0 0 24 24",
      stroke_width: "1.5",
      stroke: "currentColor",
      width: size,
      height: size,
      class: classes,
      aria: { hidden: true }
    )
  end
end
