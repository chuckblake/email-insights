# frozen_string_literal: true

require "ferrum"

class Journeys::Capture
  def self.call(event)
    raise ArgumentError unless event.email?
    return if event.frame

    browser = Ferrum::Browser.new(window_size: [680, 800], timeout: 15)
    page = browser.create_page
    page.command("Network.enable")
    page.command("Network.setBlockedURLs", urls: ["*"])
    page.main_frame.content = document(event)
    height = page.evaluate("document.body.getBoundingClientRect().height").ceil.clamp(320, 12_000)
    page.resize(width: 680, height: height)
    jpg = Base64.strict_decode64(page.screenshot(format: :jpeg, quality: 88, encoding: :base64))
    small = Base64.strict_decode64(page.screenshot(format: :jpeg, quality: 82, scale: 0.4, encoding: :base64))
    event.create_frame!(screenshot: jpg, thumbnail: small)
  ensure
    browser&.quit
  end

  def self.document(event)
    <<~HTML
      <!DOCTYPE html><html lang="en"><head><meta charset="utf-8">
      <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
      <style>
        * {box-sizing:border-box; max-width:100%; overflow-wrap:anywhere}
        body {margin:0; padding:24px; background:#fff; color:#19233b; font:16px/1.5 Arial,sans-serif}
        table {width:100%; border-collapse:collapse}
        header {font:bold 20px/1.3 Arial,sans-serif; border-bottom:1px solid #ddd; padding:0 0 20px; margin-bottom:24px}
        .image {padding:20px; text-align:center; background:#f1f4fa; color:#58647c}
      </style></head><body><header>#{ERB::Util.html_escape(event.subject)}</header>
      #{event.clean_html}</body></html>
    HTML
  end
end
