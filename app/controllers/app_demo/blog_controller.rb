# frozen_string_literal: true

class AppDemo::BlogController < AppDemo::BaseController
  def index
    @posts = if defined?(Railspress::Post) && Railspress::Post.table_exists?
      Railspress::Post.published.includes(:category, :tags).ordered.limit(10)
    else
      []
    end
  end
end
