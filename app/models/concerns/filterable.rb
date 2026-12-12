# frozen_string_literal: true

# Adds a `.filter_by` scope for declarative filtering by enum, boolean, array, and date range columns.
#
# Usage:
#   class User < ApplicationRecord
#     include Filterable
#     filterable_by role: :enum, active: :boolean, created_at: :date_range
#   end
#
#   class User < ApplicationRecord
#     include Filterable
#     filterable_by role: :enum, created_at: :date_range
#   end
#
#   # Querying — reads from params hash, skips blank values
#   User.filter_by(roles: ["admin", "user"], date_range: "week")
#   Account.filter_by(date_range: "month")
#   User.filter_by({})  # returns all (no-op)
#
# Filter types:
#   :enum       — WHERE column IN (values). Param is pluralized column name (role → roles).
#   :boolean    — WHERE column = true/false. Param is column name.
#   :array      — WHERE column && ARRAY[values]::text[]. PostgreSQL array overlap.
#   :date_range — WHERE column >= range_start. Param is "date_range" with predefined keys.
#   :scope      — Delegates to a model scope named filter_by_{column}. Param is column name.
#
module Filterable
  extend ActiveSupport::Concern

  DATE_RANGES = {
    "today" => -> { Date.current.all_day },
    "week" => -> { 1.week.ago.. },
    "month" => -> { 1.month.ago.. },
    "quarter" => -> { 3.months.ago.. }
  }.freeze

  class_methods do
    def filterable_by(**declarations)
      validate_filterable_declarations!(declarations)

      scope :filter_by, ->(filter_params) {
        return all if filter_params.blank?
        filter_params = filter_params.to_unsafe_h if filter_params.respond_to?(:to_unsafe_h)
        quoted_table = model.connection.quote_table_name(model.table_name)

        result = all
        declarations.each do |column, type|
          case type
          when :enum
            param_key = column.to_s.pluralize
            values = Array(filter_params[param_key] || filter_params[param_key.to_sym]).reject(&:blank?)
            result = result.where(column => values) if values.any?
          when :boolean
            value = filter_params[column.to_s] || filter_params[column]
            result = result.where(column => value.to_s == "true") if value.present?
          when :array
            values = Array(filter_params[column.to_s] || filter_params[column]).reject(&:blank?)
            if values.any?
              quoted_column = model.connection.quote_column_name(column)
              result = result.where("#{quoted_table}.#{quoted_column} && ARRAY[?]::text[]", values)
            end
          when :date_range
            range_key = filter_params["date_range"] || filter_params[:date_range]
            range = DATE_RANGES[range_key.to_s]
            result = result.where(column => range.call) if range
          when :scope
            value = filter_params[column.to_s] || filter_params[column]
            if value.present?
              scope_name = :"filter_by_#{column}"
              raise ArgumentError, "#{model.name} must define #{scope_name} for filterable_by ... :scope" unless result.respond_to?(scope_name)

              result = result.public_send(scope_name, value)
            end
          end
        end
        result
      }

      define_singleton_method(:filter_declarations) { declarations }
    end

    private

    def validate_filterable_declarations!(declarations)
      declarations.each do |column, type|
        raise ArgumentError, "Unsupported filter type #{type.inspect} for #{column.inspect}" unless %i[enum boolean array date_range scope].include?(type)
        next if type == :scope
        next unless table_ready?
        next if column_names.include?(column.to_s)

        raise ArgumentError, "Unknown filterable column #{column.inspect} for #{name}"
      end
    end
  end
end
