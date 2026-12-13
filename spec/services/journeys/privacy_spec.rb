# frozen_string_literal: true

require "rails_helper"
require "ferrum"

RSpec.describe Journeys::AddressWords do
  it "exposes exactly 2,000 distinct lowercase words, including maple and lantern" do
    words = described_class::WORDS
    expect(words).to be_frozen
    expect(words.size).to eq(2_000)
    expect(words.uniq.size).to eq(2_000)
    expect(words).to all(be_a(String).and(match(/\A[a-z]+\z/)))
    expect(words).to include("maple", "lantern")
    expect(described_class::SET).to eq(words.to_set)
  end
end

RSpec.describe Journeys::Redactor do
  let(:token) { "0123456789abcdef" * 2 }
  let(:address) { "ei-#{token}@mailbox.invalid" }
  let(:offers) { "15% off; Free shipping at $75" }

  # The criterion's reading of an output, written without the Redactor: tags
  # and whitespace are removed before each percent/entity decode, until stable.
  def normalized(value, compact: true)
    current = value.to_s
    10.times do
      candidate = current.gsub(/<[^>]*>/m, "")
      candidate = candidate.gsub(/[[:space:]\p{Cf}]/, "") if compact
      candidate = CGI.unescapeHTML(URI::DEFAULT_PARSER.unescape(candidate))
      return candidate.downcase if candidate == current

      current = candidate
    end
    raise "the output did not settle within ten rounds"
  end

  def expect_alias_free(*outputs, markers: ["maple-lantern"])
    outputs.flatten.each do |output|
      [output, Nokogiri::HTML5.fragment(output).text].each do |reading|
        markers.each { |marker| expect(normalized(reading)).not_to include(normalized(marker)) }
      end
    end
  end

  # For outputs that keep a boundary nonmatch such as maple-lantern-extra.
  def expect_no_bounded_alias(*outputs)
    outputs.flatten.each do |output|
      [output, Nokogiri::HTML5.fragment(output).text].each do |reading|
        [normalized(reading, compact: false), normalized(reading)].each do |value|
          expect(value).not_to match(/(?<![a-z0-9_-])maple-lantern(?![a-z0-9_-])/)
        end
      end
    end
  end

  def expect_offers(value)
    expect(value).to include("15% off", "Free shipping at $75")
  end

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

  describe "readable aliases" do
    split_markers = [
      "maple-lantern", "MAPLE-LANTERN", "maple%2Dlantern", "maple%252Dlantern", "maple&#45;lantern",
      "maple&#x2d;lantern", "ma<b>ple</b>-la<span>ntern</span>", "ma<code>ple</code>-la<span>ntern</span>",
      "ma<div>ple</div>-lantern", "maple<br>-lantern", "maple%<b>2D</b>lantern", "maple&<b>#45;</b>lantern",
      "maple%<b> 2D</b>lantern", "maple&<b> #45;</b>lantern"
    ]

    ["inbox.example", nil].each do |domain|
      context "with JOURNEY_INBOUND_DOMAIN #{domain.inspect}" do
        around do |example|
          old = ENV["JOURNEY_INBOUND_DOMAIN"]
          ENV["JOURNEY_INBOUND_DOMAIN"] = domain
          example.run
        ensure
          ENV["JOURNEY_INBOUND_DOMAIN"] = old
        end

        split_markers.product(["", "@inbox.example"]).each do |marker, suffix|
          it "omits #{(marker + suffix).inspect} from clean, message and safe? while keeping the offers" do
            input = "Offer: #{marker}#{suffix}; #{offers}"

            cleaned = described_class.clean(input)
            expect_alias_free(cleaned)
            expect_offers(cleaned)
            expect(cleaned).not_to include("inbox.example") if suffix.present?
            expect(described_class.safe?(marker + suffix)).to be(false)

            [{ "TextBody" => input }, { "HtmlBody" => "<p>#{input}</p>" }].each do |payload|
              text, html = described_class.message(payload)
              expect_alias_free(text, html)
              expect_offers(text)
              expect_offers(Nokogiri::HTML5.fragment(html).text)
            end
          end
        end
      end
    end

    it "matches any two different vocabulary words, assigned or not" do
      words = Journeys::AddressWords::WORDS
      [[words.first, words.last], [words[500], words[1_500]]].each do |left, right|
        ["#{left}-#{right}", "#{right}-#{left}"].each do |pair|
          expect(described_class.safe?(pair)).to be(false)
          expect_alias_free(described_class.clean(pair), markers: [pair])
          expect_alias_free(described_class.message("HtmlBody" => "<p>#{pair}</p>"), markers: [pair])
        end
      end
    end

    it "decodes an encoded domain separator as well as an encoded local part" do
      marker = "maple-lantern%2540inbox.example"
      expect(described_class.safe?(marker)).to be(false)
      expect_alias_free(described_class.clean(marker))
      expect_alias_free(described_class.message("HtmlBody" => "<p>#{marker}</p>"))
    end

    it "checks emitted alt text and a pair that masking exposes" do
      [
        '<img alt="maple">-lantern',
        "<span>maple-lantern</span><i>https://x.example</i>",
        "<div>see ma<br>ple-lantern now https://x.example/maple-lantern-extra</div>"
      ].each do |html|
        expect_alias_free(described_class.message("HtmlBody" => html))
      end
      text, = described_class.message("HtmlBody" => "<div>see ma<br>ple-lantern now https://x.example/maple-lantern-extra</div>")
      expect(text).to eq("see [redacted] now [link]")
    end

    it "does not turn a nonmatch into an alias when clipping image alt text" do
      text, html = described_class.message("HtmlBody" => %(<img alt="#{'A ' * 63}.maple-lantern-extra">))
      expect_no_bounded_alias(text, html)
    end

    it "redacts plain and split hexadecimal aliases through every interface" do
      hex_markers = [token, "ei-#{token}", "EI-#{token.upcase}", "ei-<b>#{token.first(8)}</b><span>#{token.last(24)}</span>"]
      hex_markers.product(["", "@inbox.example"]).each do |marker, suffix|
        input = "#{marker}#{suffix}; #{offers}"
        cleaned = described_class.clean(input)
        expect_alias_free(cleaned, markers: [token])
        expect_offers(cleaned)
        expect(described_class.safe?(marker + suffix)).to be(false)
        [{ "TextBody" => input }, { "HtmlBody" => "<p>#{input}</p>" }].each do |payload|
          text, html = described_class.message(payload)
          expect_alias_free(text, html, markers: [token])
          expect_offers(text)
        end
      end
    end

    %w[maple-maple 1maple-lantern _maple-lantern maple-lantern-extra maple-lantern1 maple-lantern_].each do |nonmatch|
      it "keeps the boundary nonmatch #{nonmatch.inspect} readable" do
        expect(described_class.clean(nonmatch)).to eq(nonmatch)
        expect(described_class.safe?(nonmatch)).to be(true)
        text, html = described_class.message("HtmlBody" => "<p>#{nonmatch}</p>")
        expect(normalized(text)).to include(nonmatch)
        expect(normalized(Nokogiri::HTML5.fragment(html).text)).to include(nonmatch)
      end

      it "still redacts a full address whose local part is #{nonmatch.inspect}" do
        full = "#{nonmatch}@inbox.example"
        expect(described_class.safe?(full)).to be(false)
        expect_alias_free(described_class.clean(full), markers: [full, nonmatch])
        expect_alias_free(described_class.message("HtmlBody" => "<p>#{full}</p>"), markers: [full, nonmatch])
      end
    end

    {
      "<span>1</span><b>maple-lantern</b>" => "1maple-lantern",
      "<span>_</span><b>maple-lantern</b>" => "_maple-lantern",
      "<b>maple-lantern</b><i>-extra</i>" => "maple-lantern-extra",
      "<span>1</span><b>maple-lantern</b><i>https://x.example</i>" => "1maple-lantern"
    }.each do |html, nonmatch|
      it "judges the boundary in joined context across inline nodes in #{html.inspect}" do
        text, clean_html = described_class.message("HtmlBody" => html)
        expect(normalized(text)).to include(nonmatch)
        expect(normalized(Nokogiri::HTML5.fragment(clean_html).text)).to include(nonmatch)
      end
    end

    it "keeps the offers and a nonmatch beside an actual alias" do
      input = "maple-lantern; maple-lantern-extra; #{offers}"
      cleaned = described_class.clean(input)
      text, html = described_class.message("HtmlBody" => "<p>#{input}</p>")

      expect(cleaned).to eq("[redacted]; maple-lantern-extra; #{offers}")
      [cleaned, text, Nokogiri::HTML5.fragment(html).text].each do |value|
        expect(value).to include("maple-lantern-extra")
        expect_offers(value)
        expect_no_bounded_alias(value)
      end
    end

    it "keeps a field-length cut from exposing an alias at the end of a message" do
      text, html = described_class.message("TextBody" => ("X " * 14_993) + ".maple-lantern-extra")
      expect_no_bounded_alias(text, html)

      # Renderer spacing makes the first maple-lantern a bounded pair already;
      # the cut must not expose a second occurrence at the end.
      html = "<span>1</span><b>maple-lantern</b><span>#{'X ' * 14_985}.maple-lantern-extra</span>"
      text, clean_html = described_class.message("HtmlBody" => html)
      [text, Nokogiri::HTML5.fragment(clean_html).text].each do |value|
        expect(normalized(value, compact: false)).not_to match(/\.maple-lantern\z/)
        expect(normalized(value)).not_to match(/\.maple-lantern\z/)
      end
    end

    it "keeps the spacing of the offers around a split encoding" do
      ["maple%<b> 2D</b>lantern", "maple&<b> #45;</b>lantern"].each do |marker|
        expect(described_class.clean("#{marker} 15% off")).to eq("[redacted] 15% off")

        input = "#{marker}; #{offers}"
        expect(described_class.clean(input)).to eq("[redacted]; #{offers}")
        text, = described_class.message("TextBody" => input)
        expect(text).to eq("[redacted]; #{offers}")
        text, html = described_class.message("HtmlBody" => "<p>#{input}</p>")
        expect(text).to eq("[redacted]; #{offers}")
        expect_offers(Nokogiri::HTML5.fragment(html).text)
        expect_alias_free(text, html)
      end
    end

    it "keeps a cut beside inline markup from exposing an alias" do
      # The renderer spaces inline nodes, so the cut lands between .maple-lantern and -extra.
      html = "<span>#{'X ' * 14_993}</span><b>.maple-lantern</b><i>-extra</i>"
      text, clean_html = described_class.message("HtmlBody" => html)
      expect(text.length).to be <= 30_000
      expect_no_bounded_alias(text)
      expect(normalized(Nokogiri::HTML5.fragment(clean_html).text)).to include("maple-lantern-extra")

      text, = described_class.message("HtmlBody" => "<span>Hi</span><b>.maple-lantern</b><i>-extra</i>")
      expect(normalized(text)).to include("maple-lantern-extra")
    end

    it "redacts hex that reads as one run once a split encoding is joined" do
      ["%<b>38</b>", "%<b> 38</b>", "% 38"].each do |split|
        input = "ei-#{token.first(8)}#{split}#{token.last(23)}; #{offers}"
        expect(described_class.clean(input)).to eq("[redacted]; #{offers}")
        expect(described_class.safe?(input)).to be(false)
        [{ "TextBody" => input }, { "HtmlBody" => "<p>#{input}</p>" }].each do |payload|
          text, html = described_class.message(payload)
          expect_alias_free(text, html, markers: [token])
          expect_offers(text)
          expect_offers(Nokogiri::HTML5.fragment(html).text)
        end
      end
    end

    it "reads quoted attributes and comments as a browser does when joining a split alias" do
      ["ma<b title='>'>ple</b>-lantern", 'ma<b title=">">ple</b>-la<span>ntern</span>', "ma<!-- > -->ple-lantern"].each do |marker|
        input = "#{marker}; #{offers}"
        cleaned = described_class.clean(input)
        expect(cleaned).to eq("[redacted]; #{offers}")
        expect_alias_free(cleaned)
        expect(described_class.safe?(marker)).to be(false)
        [{ "TextBody" => input }, { "HtmlBody" => "<p>#{input}</p>" }].each do |payload|
          text, html = described_class.message(payload)
          expect_alias_free(text, html)
          expect_offers(text)
          expect_offers(Nokogiri::HTML5.fragment(html).text)
        end
      end
    end

    it "redacts hex that only joins after decoding spaces it again" do
      # %25%20 decodes to "% ", so a second whitespace-free decode reads %38 as 8.
      input = "ei-#{token.first(8)}% 25% 2038#{token.last(23)}; #{offers}"
      expect(described_class.clean(input)).to eq("[redacted]; #{offers}")
      expect(described_class.safe?(input)).to be(false)
      [{ "TextBody" => input }, { "HtmlBody" => "<p>#{input}</p>" }].each do |payload|
        text, html = described_class.message(payload)
        expect(text).to eq("[redacted]; #{offers}")
        expect_alias_free(text, html, markers: [token])
        expect_offers(Nokogiri::HTML5.fragment(html).text)
      end
    end

    it "keeps the offers' spacing around a readable pair that only joins after decoding spaces it again" do
      # %25%20 decodes to "% ", so a second whitespace-free decode reads %2D as a hyphen.
      input = "maple% 25% 202Dlantern; #{offers}"
      cleaned = described_class.clean(input)
      expect_alias_free(cleaned)
      expect_offers(cleaned)
      expect(described_class.safe?(input)).to be(false)
      [{ "TextBody" => input }, { "HtmlBody" => "<p>#{input}</p>" }].each do |payload|
        text, html = described_class.message(payload)
        expect_alias_free(text, html)
        expect_offers(text)
        expect_offers(Nokogiri::HTML5.fragment(html).text)
      end
    end

    it "reads character references as a browser does, including HTML5 names and a missing semicolon" do
      ["maple-&NewLine;lantern", "maple&#45lantern", "maple&#x2dlantern", "maple&amp;#45lantern"].each do |marker|
        input = "#{marker}; #{offers}"
        cleaned = described_class.clean(input)
        expect_alias_free(cleaned)
        expect_offers(cleaned)
        expect(described_class.safe?(marker)).to be(false)
        expect(described_class.safe?(input)).to be(false)
        [{ "TextBody" => input }, { "HtmlBody" => "<p>#{input}</p>" }].each do |payload|
          text, html = described_class.message(payload)
          expect_alias_free(text, html)
          expect_offers(text)
          expect_offers(Nokogiri::HTML5.fragment(html).text)
        end
      end
      expect(described_class.clean("AT&T and Q&A; #{offers}")).to eq("AT&T and Q&A; #{offers}")
    end

    it "reads text the HTML parser moves, such as stray text inside a table" do
      tabled = "<table><tr><td>-lantern</td></tr>maple</table>"
      hex = "<table><tr><td>#{token.last(24)}</td></tr>ei-#{token.first(8)}</table>"
      [[tabled, "maple-lantern"], [hex, token]].each do |marker, value|
        input = "#{marker}; #{offers}"
        cleaned = described_class.clean(input)
        expect(cleaned).to eq("[redacted]; #{offers}")
        expect_alias_free(cleaned, markers: [value])
        expect(described_class.safe?(input)).to be(false)
        [{ "TextBody" => input }, { "HtmlBody" => "<p>#{input}</p>" }].each do |payload|
          text, html = described_class.message(payload)
          expect_alias_free(text, html, markers: [value])
          expect_offers(text)
          expect_offers(Nokogiri::HTML5.fragment(html).text)
        end
      end
    end

    it "keeps text the parser moves when it reads the rendered email out of the output" do
      # The source tree reads -lantern before maple. The renderer writes the
      # caption as a span, which the parser moves before the table.
      captioned = "<table><tbody><tr><td>-lantern</td></tr></tbody><caption>maple</caption></table>"
      hex = "<table><tbody><tr><td>#{token.last(24)}</td></tr></tbody><caption>ei-#{token.first(8)}</caption></table>"
      [[captioned, "maple-lantern"], [hex, token]].each do |marker, value|
        input = "#{marker}; #{offers}"
        [{ "TextBody" => input }, { "HtmlBody" => input }, { "HtmlBody" => "<p>#{input}</p>" }].each do |payload|
          text, html = described_class.message(payload)
          expect_alias_free(text, html, markers: [value])
          expect_offers(text)
          expect_offers(Nokogiri::HTML5.fragment(html).text)
        end
      end

      # Inline nonmatches still render, because their order does not change.
      text, html = described_class.message("HtmlBody" => "<p><span>1</span><b>maple-lantern</b> #{offers}</p>")
      expect(html).to include("<b ")
      expect(normalized(text)).to include("1maple-lantern")
    end

    it "treats a literal tag in plain text as a boundary and catches hidden and exposed pairs" do
      expect(described_class.clean("1<b>maple-lantern</b>")).to eq("1<b>[redacted]</b>")
      expect(described_class.clean("x <maple-lantern> y")).to eq("x <[redacted]> y")
      expect(described_class.clean("ma&#8203;ple-lantern")).to eq("[redacted]")
      expect(described_class.clean("maple-lanternhttps://x.example")).to eq("[redacted][link]")
      expect(described_class.clean("maple% 2Dlantern")).to eq("[redacted]")
      expect(described_class.clean("maple& #45;lantern")).to eq("[redacted]")
      expect(described_class.clean("ma ple-lantern 15% off")).to eq("[redacted] 15% off")
      expect(described_class.clean("ei-<b>#{token.first(8)}</b><span>#{token.last(24)}</span>")).to eq("[redacted]")
    end

    it "ignores a pair that the reader never sees and keeps ordinary prose" do
      text, html = described_class.message("HtmlBody" =>
        %(<p>Visible offer<span hidden>maple-lantern</span><span style="display:none">lantern-maple</span></p>))
      expect(text).to eq("Visible offer")
      expect(html).to start_with("<p ").and include("Visible offer")
      expect(html).not_to include("maple")
      prose = "Garden tools, 15% off. Free shipping at $75"
      expect(described_class.clean(prose)).to eq(prose)
    end

    it "passes Ferrum a screenshot document without the alias" do
      subject_line = described_class.clean("Your ma<b>ple</b>-la<span>ntern</span>@inbox.example welcome")
      _, html = described_class.message("HtmlBody" => "<p>Hi ma<b>ple</b>-la<span>ntern</span>, #{offers}</p>")
      event = instance_double(JourneyEvent, email?: true, frame: nil, subject: subject_line, clean_html: html)
      frame = instance_double(Ferrum::Frame)
      page = instance_double(Ferrum::Page, main_frame: frame, command: nil, resize: nil)
      browser = instance_double(Ferrum::Browser, create_page: page, quit: nil)
      allow(Ferrum::Browser).to receive(:new).and_return(browser)
      allow(page).to receive(:evaluate).and_return(1300)
      allow(page).to receive(:screenshot).and_return(Base64.strict_encode64("frame"))
      allow(event).to receive(:create_frame!)
      documents = []
      allow(frame).to receive(:content=) { |document| documents << document }

      Journeys::Capture.call(event)

      expect(documents.size).to eq(1)
      expect_alias_free(documents.first, markers: ["maple-lantern", "inbox.example"])
      expect(documents.first).not_to match(/maple|lantern|inbox\.example/i)
      expect_offers(Nokogiri::HTML5.fragment(documents.first).text)
    end
  end
end

RSpec.describe Journeys::Edition do
  def edition(**copy)
    copy = copy.transform_keys(&:to_s)
    finding = { "heading" => "The first offer", "text" => "The message offered a saving.", "sources" => [123] }
    { "title" => "An editorial review", "intro" => "The customer received an introductory offer." }
      .merge(copy.slice("title", "intro"))
      .merge("findings" => [finding.merge(copy.slice("heading", "text"))])
  end

  %i[title intro heading text].product(["maple-lantern", "maple-lantern@inbox.example"]).each do |field, marker|
    it "rejects generated #{field} copy holding #{marker.inspect}" do
      expect { described_class.validate(edition(field => "Copy #{marker}"), [123]) }.to raise_error(described_class::Invalid)
    end
  end

  it "accepts ordinary generated prose that cites the snapshot" do
    expect(described_class.validate(edition, [123])).to include(edition.merge("event_ids" => [123]))
  end

  # The prompt's evidence excerpt is cut at a safe word, so the permitted
  # nonmatch maple-lantern-extra never reaches the AI client as a bounded pair.
  describe ".build evidence excerpts" do
    fixtures :accounts

    let(:bounded) { /(?<![A-Za-z0-9_-])maple-lantern(?![A-Za-z0-9_-])/i }
    let(:report) do
      accounts(:default_account).journey_reports.create!(brand: "Cliffs", slug: "cliffs", week_of: JourneyReport.current_week)
    end
    let(:subscriber) { report.profiles.create!(label: "Subscriber", address_digest: JourneyProfile.digest("ei-#{'c' * 32}@inbox.example")) }
    let(:shopper) { report.profiles.create!(label: "Shopper", address_digest: JourneyProfile.digest("ei-#{'d' * 32}@inbox.example")) }

    def evidence(body:, profile: subscriber, kind: "email", at: Time.utc(2026, 12, 13, 12), subject: "A welcome offer")
      profile.events.create!(kind: kind, subject: subject, body: body, occurred_at: at,
        delivery_digest: (SecureRandom.hex(32) if kind == "email"))
    end

    # Builds the edition through a stubbed AI client and returns the evidence
    # rows from the final line of the prompt it received.
    def rows_sent(events)
      stored = events.to_h { |event| [event.id, event.reload.body] }
      copy = {
        title: "A welcome offer", intro: "The observed sequence.",
        findings: [{ heading: "The evidence", text: "The sequence includes an email.", sources: events.map(&:id) }]
      }
      client = instance_double(Ai::Clients::RubyLLM, ask: copy.to_json)
      prompt = nil
      expect(Ai::Client).to receive(:from_prompt).once do |received|
        prompt = received
        client
      end

      described_class.build(report)

      expect(prompt.account).to eq(report.account)
      expect(prompt.content).to include(report.brand.to_json)
      events.each { |event| expect(event.reload.body).to eq(stored.fetch(event.id)) }
      rows = JSON.parse(prompt.content.lines.reject { |line| line.strip.empty? }.last)
      rows.each { |row| expect(row.fetch("text").length).to be <= 1200 }
      rows
    end

    it "drops an unsafe final word from the excerpt" do
      rows = rows_sent([evidence(body: ("X " * 593) + ".maple-lantern-extra")])

      expect(rows.sole.fetch("text")).to eq(("X " * 593).rstrip)
      expect(rows.sole.fetch("text").length).to eq(1185)
      expect(rows.sole.fetch("text")).not_to match(bounded)
    end

    it "shortens ordinary prose at a word without an ellipsis" do
      rows = rows_sent([evidence(body: "Free shipping. " * 81)])

      expect(rows.sole.fetch("text")).to eq(("Free shipping. " * 80).rstrip)
      expect(rows.sole.fetch("text").length).to eq(1199)
    end

    it "sends fitting bodies verbatim, including a nonmatch and the exact limit" do
      bodies = ["15% off; maple-lantern-extra; Free shipping at $75", ("X " * 599) + "OK"]
      events = bodies.map { |body| evidence(body: body) }

      expect(rows_sent(events).map { |row| row.fetch("text") }).to eq(bodies)
    end

    it "keeps the row with empty text when no word fits" do
      event = evidence(body: "Z" * 1201)

      expect(rows_sent([event])).to contain_exactly(include("id" => event.id, "text" => ""))
    end

    it "keeps every row and its metadata in occurred_at then id order across profiles" do
      start = Time.utc(2026, 12, 13, 12)
      late = evidence(body: "Late offer.", profile: shopper, at: start + 3.hours, subject: "Last offer")
      early = evidence(body: "Added a backpack.", kind: "cart", at: start, subject: "Cart activity")
      first_tie = evidence(body: "Viewed a backpack.", profile: shopper, kind: "browse", at: start + 1.hour, subject: "Browse activity")
      second_tie = evidence(body: "Clicked an offer.", kind: "click", at: start + 1.hour, subject: "Click activity")
      rows = rows_sent([late, early, first_tie, second_tie])

      expect(rows).to eq([early, first_tie, second_tie, late].map do |event|
        { "id" => event.id, "profile" => event.journey_profile.label, "type" => event.kind,
          "at" => event.reload.occurred_at.iso8601, "subject" => event.subject, "text" => event.body }
      end)
    end
  end
end
