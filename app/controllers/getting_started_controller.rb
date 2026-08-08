# frozen_string_literal: true

class GettingStartedController < ApplicationController
  def show
    @checklist = Onboarding::Checklist.for(current_user.account)
  end
end
