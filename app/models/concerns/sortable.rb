# frozen_string_literal: true

# Adds a `.sorted_by` scope for declarative sorting by model columns, association columns,
# and custom model scopes.
#
# Usage:
#   class User < ApplicationRecord
#     include Sortable
#
#     sortable_by :id, :email_address, :created_at,
#       account_name: { join: :account, column: :name },
#       default: { column: :created_at, direction: :desc }
#   end
#
#   class Account < ApplicationRecord
#     include Sortable
#
#     sortable_by :id, :name, users_count: :scope,
#       default: { column: :created_at, direction: :desc }
#
#     scope :sort_by_users_count, ->(direction) {
#       users = User.arel_table
#       left_joins(:users)
#         .group(arel_table[:id])
#         .reorder(users[:id].count.public_send(Sortable.arel_direction(direction)))
#     }
#   end
#
#   User.sorted_by(sort: "email_address", direction: "asc")
#   Account.sort_state(params) # => { column: "created_at", direction: "desc" }
#
module Sortable
  extend ActiveSupport::Concern

  included do
    class_attribute :sort_declarations, instance_writer: false, default: {}
    class_attribute :sort_default_state, instance_writer: false, default: nil
  end

  def self.arel_direction(direction)
    direction.to_s == "asc" ? :asc : :desc
  end

  def self.sql_direction(direction)
    arel_direction(direction).to_s.upcase
  end

  class_methods do
    def sortable_by(*columns, default:, **declarations)
      normalized_declarations = normalize_sort_declarations(columns, declarations)
      validate_sort_declarations!(normalized_declarations)

      self.sort_declarations = normalized_declarations
      self.sort_default_state = normalize_default_sort(default, normalized_declarations)

      scope :sorted_by, ->(sort_params) {
        sort_state = model.sort_state(sort_params)
        model.apply_sorting(self, sort_state)
      }
    end

    def sort_state(sort_params)
      declarations = sort_declarations
      raise ArgumentError, "#{name} has not declared sortable_by" if declarations.blank?

      params = normalize_sort_params(sort_params)
      requested_column = params["sort"].presence
      requested_direction = params["direction"].presence

      column = declarations.key?(requested_column) ? requested_column : sort_default_state.fetch(:column)
      direction = %w[asc desc].include?(requested_direction) ? requested_direction : sort_default_state.fetch(:direction)

      { column:, direction: }
    end

    def sort_column(sort_params)
      sort_state(sort_params).fetch(:column)
    end

    def sort_direction(sort_params)
      sort_state(sort_params).fetch(:direction)
    end

    def apply_sorting(relation, sort_state)
      declaration = sort_declarations.fetch(sort_state.fetch(:column))
      direction = sort_state.fetch(:direction)

      case declaration.fetch(:type)
      when :column
        relation.reorder(arel_table[declaration.fetch(:column)].public_send(Sortable.arel_direction(direction)))
      when :association
        reflection = reflect_on_association(declaration.fetch(:join))
        association_table = reflection.klass.arel_table

        relation
          .left_joins(declaration.fetch(:join))
          .reorder(association_table[declaration.fetch(:column)].public_send(Sortable.arel_direction(direction)))
      when :scope
        scope_name = :"sort_by_#{sort_state.fetch(:column)}"
        raise ArgumentError, "#{name} must define #{scope_name} for sortable_by ... :scope" unless relation.respond_to?(scope_name)

        relation.public_send(scope_name, direction)
      else
        raise ArgumentError, "Unknown sort declaration type: #{declaration.fetch(:type)}"
      end
    end

    private

    def normalize_sort_declarations(columns, declarations)
      column_declarations = columns.index_with do |column|
        { type: :column, column: column.to_s }
      end.stringify_keys

      custom_declarations = declarations.transform_values do |value|
        case value
        when :scope
          { type: :scope }
        when Hash
          join = value[:join] || value["join"]
          column = value[:column] || value["column"]
          raise ArgumentError, "Association sort declarations require :join and :column" if join.blank? || column.blank?

          { type: :association, join: join.to_sym, column: column.to_s }
        else
          raise ArgumentError, "Unsupported sort declaration: #{value.inspect}"
        end
      end

      column_declarations.merge(custom_declarations.stringify_keys)
    end

    def validate_sort_declarations!(declarations)
      declarations.each do |sort_key, declaration|
        case declaration.fetch(:type)
        when :column
          validate_sort_column!(declaration.fetch(:column), sort_key)
        when :association
          validate_association_sort!(sort_key, declaration)
        when :scope
          next
        else
          raise ArgumentError, "Unknown sort declaration type: #{declaration.fetch(:type)}"
        end
      end
    end

    def validate_sort_column!(column_name, sort_key)
      return unless table_ready?
      return if column_names.include?(column_name)

      raise ArgumentError, "Unknown sortable column #{column_name.inspect} for #{name} (sort key #{sort_key.inspect})"
    end

    def validate_association_sort!(sort_key, declaration)
      reflection = reflect_on_association(declaration.fetch(:join))
      raise ArgumentError, "Unknown sortable association #{declaration.fetch(:join).inspect} for #{name} (sort key #{sort_key.inspect})" unless reflection

      column_name = declaration.fetch(:column)
      return unless reflection.klass.table_ready?
      return if reflection.klass.column_names.include?(column_name)

      raise ArgumentError,
        "Unknown sortable association column #{column_name.inspect} for #{reflection.klass.name} (sort key #{sort_key.inspect})"
    end

    def normalize_default_sort(default, declarations)
      raise ArgumentError, "sortable_by requires a default: { column:, direction: }" if default.blank?

      column = (default[:column] || default["column"]).to_s
      direction = (default[:direction] || default["direction"]).to_s

      raise ArgumentError, "Default sortable column #{column.inspect} is not declared" unless declarations.key?(column)
      raise ArgumentError, "Default sortable direction must be asc or desc" unless %w[asc desc].include?(direction)

      { column:, direction: }
    end

    def normalize_sort_params(sort_params)
      return {} if sort_params.blank?
      return sort_params.to_unsafe_h.stringify_keys if sort_params.respond_to?(:to_unsafe_h)

      sort_params.to_h.stringify_keys
    end
  end
end
