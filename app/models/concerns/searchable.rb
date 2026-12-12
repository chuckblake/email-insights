# frozen_string_literal: true

# Adds a `.search` scope for case-insensitive fuzzy matching across columns and associations.
#
# Usage:
#   # Same-table columns only
#   searchable_by :email_address, :first_name, :last_name
#
#   # With association columns
#   searchable_by :name, account: :name
#   searchable_by account: [:name]
#
#   # Querying
#   User.search("jane")  # matches across all declared columns
#   User.search(nil)     # returns all (no-op)
#
module Searchable
  extend ActiveSupport::Concern

  class_methods do
    def searchable_by(*columns, **associations)
      validate_searchable_columns!(columns)
      validated_associations = validate_searchable_associations!(associations)

      scope :search, ->(query) {
        return all if query.blank?
        q = "%#{model.sanitize_sql_like(query)}%"
        base_table = model.connection.quote_table_name(model.table_name)

        conditions = []

        # Same-table columns
        columns.each do |col|
          conditions << "#{base_table}.#{model.connection.quote_column_name(col)} ILIKE :q"
        end

        # Association columns (joins resolved via reflection)
        join_names = []
        validated_associations.each do |assoc, cols|
          join_names << assoc
          reflection = model.reflect_on_association(assoc)
          assoc_table = model.connection.quote_table_name(reflection.klass.table_name)

          Array(cols).each do |col|
            conditions << "#{assoc_table}.#{model.connection.quote_column_name(col)} ILIKE :q"
          end
        end

        scope = join_names.any? ? joins(*join_names) : all
        scope.where(conditions.join(" OR "), q: q)
      }
    end

    private

    def validate_searchable_columns!(columns)
      columns.each do |column|
        next unless table_ready?
        next if column_names.include?(column.to_s)

        raise ArgumentError, "Unknown searchable column #{column.inspect} for #{name}"
      end
    end

    def validate_searchable_associations!(associations)
      associations.each_with_object({}) do |(assoc, cols), validated|
        reflection = reflect_on_association(assoc)
        raise ArgumentError, "Unknown searchable association #{assoc.inspect} for #{name}" unless reflection

        Array(cols).each do |column|
          next unless reflection.klass.table_ready?
          next if reflection.klass.column_names.include?(column.to_s)

          raise ArgumentError, "Unknown searchable association column #{column.inspect} for #{reflection.klass.name}"
        end

        validated[assoc] = Array(cols).map(&:to_s)
      end
    end
  end
end
