# frozen_string_literal: true

# Generic sortable-table helper for all layouts.
# Reads @sort_column and @sort_direction set by the controller.
# Uses icon() dispatcher for theme-aware sort indicators.
#
# Usage in views:
#   sortable_column("name", "Company", path_helper: :documents_path)
#
module TablesHelper
  # Sortable column header link with direction toggle and chevron icon.
  # @param column [String] column name for sorting
  # @param title [String] display title (defaults to column.titleize)
  # @param path_helper [Symbol] route helper method (e.g., :documents_path)
  # @param path_args [Array] additional arguments for nested routes
  # @param frame [String] turbo frame ID (optional)
  def sortable_column(column, title = nil, path_helper:, path_args: [], frame: nil)
    title ||= column.titleize
    direction = column == @sort_column && @sort_direction == "asc" ? "desc" : "asc"

    query_params = request.query_parameters.merge(sort: column, direction: direction)

    link_options = {
      class: "inline-flex items-center gap-1 text-muted-foreground hover:text-foreground transition",
      data: { turbo_action: "advance" }
    }
    link_options[:data][:turbo_frame] = frame if frame

    path = if path_args.any?
      send(path_helper, *path_args, query_params)
    else
      send(path_helper, query_params)
    end

    link_to path, link_options do
      concat content_tag(:span, title)
      concat sort_direction_icon(column) if column == @sort_column
    end
  end

  private

  def sort_direction_icon(column)
    return unless column == @sort_column

    icon_name = @sort_direction == "asc" ? :chevron_up : :chevron_down
    icon(icon_name, size: 16, css_class: "text-foreground")
  end
end
