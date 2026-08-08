# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include CurrentRequest
  include Authentication
  include Themeable

  # Always resume session to detect logged-in users (even on public pages).
  # This doesn't redirect — just sets Current.session if a cookie exists.
  before_action :resume_session

  # AppFormBuilder only ADDS helpers (labeled_field, labeled_select,
  # submit_button) — it never overrides FormBuilder built-ins, so existing
  # forms render identically. See docs/conventions/frontend/forms.md.
  default_form_builder AppFormBuilder

  allow_browser versions: :modern
end
