# frozen_string_literal: true

module Datable
  extend ActiveSupport::Concern

  included do
    class_attribute :_json_data_column, instance_writer: false
  end

  class_methods do
    def data_column(column_name)
      self._json_data_column = column_name

      define_method(:data_get) do |key|
        send(self.class._json_data_column)&.dig(key.to_s)
      end

      define_method(:data_set) do |key, value|
        col = self.class._json_data_column
        current = send(col) || {}
        send(:"#{col}=", current.merge(key.to_s => value))
      end

      define_method(:data_keys) do
        send(self.class._json_data_column)&.keys || []
      end
    end

    def json_data_accessors(*keys, **keys_with_options)
      keys.each do |key|
        define_method(key) { data_get(key) }
        define_method(:"#{key}=") { |value| data_set(key, value) }
      end

      keys_with_options.each do |key, options|
        default_val = options[:default]

        define_method(key) do
          value = data_get(key)
          return value unless value.nil?

          default_val.duplicable? ? default_val.dup : default_val
        end

        define_method(:"#{key}=") { |value| data_set(key, value) }
      end
    end
  end
end
