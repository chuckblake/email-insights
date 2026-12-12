# frozen_string_literal: true

require "rails_helper"
require "ferrum"

RSpec.describe Journeys::Redactor do
  let(:token) { "0123456789abcdef" * 2 }
  let(:address) { "ei-#{token}@mailbox.invalid" }

  it "removes mailbox identifiers and tracked URLs from plain text, including encoding variants" do
    text, html = described_class.message("TextBody" =>
      "15% off #{address.upcase} #{address.sub('@', '%2540')} https://unsub.invalid/#{token} #{Base64.strict_encode64(address)}")
    expect(text).to include("15% off")
    expect(html).not_to match(/mailbox|unsub|012345|ZWktMDEy/i)
  end

  it "keeps formatting while discarding markup and asset requests that could identify the mailbox" do
    _, html = described_class.message("HtmlBody" =>
      %(<table style="background-color:#aabbcc"><tr><td><div id="#{address}" onclick="x()">One</div>
      <img src="https://images.invalid/#{token}" alt="Picture">
      <style>p {display:none}</style><script>read()</script><a href="mailto:#{address}">Offer</a></td></tr></table>))
    expect(html).to include("background-color:#aabbcc", "One", "Picture", "Offer")
    expect(html).not_to match(/script|href|src|onclick|invalid|012345|<style/)
  end

  it "suppresses a split alias in the rendered email" do
    text, html = described_class.message("HtmlBody" => "<p>ei-<b>#{token.first(8)}</b><span>#{token.last(24)}</span>@mailbox.invalid</p>")
    expect([text, html].join.delete(" ")).not_to include(token)
  end

  it "sanitizes the snapshot document before a browser receives it" do
    _, html = described_class.message("HtmlBody" => "<p>&lt;script&gt;Hello&lt;/script&gt;</p>")
    event = JourneyEvent.new(subject: "<img src=x>", clean_html: html)
    document = Nokogiri::HTML5(Journeys::Capture.document(event))
    expect(document.css("script, img, [href], [src], iframe, object")).to be_empty
    expect(document.at_css("meta[http-equiv]")["content"]).to include("default-src 'none'")
  end

  it "renders once at each size without passing a live URL to the screenshot worker" do
    event = instance_double(JourneyEvent, email?: true, frame: nil, subject: "Offer", clean_html: "<p>Hi</p>")
    frame = instance_double(Ferrum::Frame)
    page = instance_double(Ferrum::Page, main_frame: frame)
    browser = instance_double(Ferrum::Browser, create_page: page)
    allow(Ferrum::Browser).to receive(:new).and_return(browser)
    expect(page).to receive(:command).with("Network.enable")
    expect(page).to receive(:command).with("Network.setBlockedURLs", urls: ["*"])
    expect(frame).to receive(:content=).with(include("<p>Hi</p>"))
    allow(page).to receive(:evaluate).and_return(1300)
    expect(page).to receive(:resize).with(width: 680, height: 1300)
    expect(page).to receive(:screenshot).with(format: :jpeg, quality: 88, encoding: :base64).and_return(Base64.strict_encode64("full"))
    expect(page).to receive(:screenshot).with(format: :jpeg, quality: 82, scale: 0.4, encoding: :base64).and_return(Base64.strict_encode64("thumb"))
    expect(event).to receive(:create_frame!).with(screenshot: "full", thumbnail: "thumb")
    expect(browser).to receive(:quit)
    Journeys::Capture.call(event)
  end
end
