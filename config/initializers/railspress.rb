# frozen_string_literal: true

Railspress.configure do |config|
  config.enable_authors
  config.enable_post_images
  config.author_scope = :authors
  config.current_author_method = :current_user
  config.enable_focal_points
  config.enable_cms

  # Image variants for performance optimization
  config.post_image_variants = {
    hero: { resize_to_fill: [1920, 1080] },  # Full hero images
    card: { resize_to_fill: [800, 450] },    # Blog cards
    thumb: { resize_to_fill: [400, 225] },   # Footer thumbnails
    og: { resize_to_fill: [1200, 630] }      # Open Graph
  }

  # Inline editing access (admin only)
  config.inline_editing_check = ->(ctx) { ctx.current_user&.staff? }
end
