# frozen_string_literal: true

class RobotsController < ApplicationController
  allow_unauthenticated_access

  def show
    respond_to do |format|
      format.text do
        render plain: <<~ROBOTS
          User-agent: *
          Allow: /
          Sitemap: #{sitemap_url}
        ROBOTS
      end
    end
  end
end
