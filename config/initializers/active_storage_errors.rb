# frozen_string_literal: true

# Handle ActiveStorage::FileNotFoundError gracefully for missing blobs.
# This happens when DB has blob records but files are missing from storage
# (e.g., staging DB synced from production but storage buckets differ).
#
# Returns a 404 with a transparent 1x1 pixel instead of a 500 error.
#
# Uses after_initialize (not to_prepare) because referencing ActiveStorage
# controllers during to_prepare triggers premature load hook errors in
# Rails edge + Ruby 4.0.

TRANSPARENT_PIXEL = Base64.decode64(
  "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII="
).freeze

Rails.application.config.after_initialize do
  [
    ActiveStorage::Representations::RedirectController,
    ActiveStorage::Representations::ProxyController,
    ActiveStorage::Blobs::RedirectController,
    ActiveStorage::Blobs::ProxyController
  ].each do |controller|
    controller.rescue_from ActiveStorage::FileNotFoundError do |exception|
      Rails.logger.warn "[ActiveStorage] File not found for blob: #{exception.message}"

      send_data TRANSPARENT_PIXEL,
                type: "image/png",
                disposition: "inline",
                status: :not_found
    end
  end
end
