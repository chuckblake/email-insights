# frozen_string_literal: true

class AppDemo::RedirectJob < ApplicationJob
  include BackgroundBroadcastable

  queue_as :default

  # Documented exemption from the ids-not-objects job idiom
  # (docs/patterns/background-jobs.md): the argument is not a record reference
  # — it's a destination URL for a demo redirect broadcast, so there is
  # nothing to re-find or re-scope. The safety obligation shifts to callers:
  # only enqueue app-generated URLs (the demo passes app_demo_root_url).
  # Never enqueue user-supplied input here — a raw param would be an
  # open-redirect vector broadcast straight to the browser.
  def perform(url)
    sleep 3

    broadcast_flash :app_demo_jobs, :info, "Redirecting you now..."
    sleep 1

    # broadcast_redirect — triggers a client-side redirect via custom Turbo Stream action
    broadcast_redirect :app_demo_jobs, url
  end
end
