# frozen_string_literal: true

class Settings::BaseController < ApplicationController
  before_action :set_current_section

  private

  def set_current_section
    @current_section = controller_name.to_sym
  end
end
