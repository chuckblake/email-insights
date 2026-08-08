# frozen_string_literal: true

class SitemapsController < ApplicationController
  allow_unauthenticated_access

  def show
    @urls = [root_url]

    respond_to do |format|
      format.xml
    end
  end
end
