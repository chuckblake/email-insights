# frozen_string_literal: true

Rails.application.console do
  def clear_cache!
    ActiveRecord::Base.connection.clear_query_cache
    Rails.cache.clear
    puts "Cache cleared!"
  end

  def setup_find_alias
    ApplicationRecord.singleton_class.class_eval do
      alias_method :/, :find unless method_defined?(:/)
    end
  end

  # Run on initial load
  setup_find_alias

  # Run after every reload
  Rails.application.reloader.to_prepare do
    ApplicationRecord.singleton_class.class_eval do
      alias_method :/, :find unless method_defined?(:/)
    end
  end
end
