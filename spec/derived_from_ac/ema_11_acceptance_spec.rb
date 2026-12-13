# frozen_string_literal: true

require "rails_helper"
require "cgi"
require "uri"
require "stringio"
require "base64"

# Independently authored before implementation. Criterion numbers refer to EMA-11.
# Setup extends the pinned base publication spec's request/log/AI/Ferrum cases.
# AuthenticationHelpers supplies member sessions; accounts/users reuse fixtures.
# No shared journey fixture or capture/log support module exists in the supplied
# harness inventory, so those setup helpers remain local to this assigned file.
# Boundary nonmatches use a bounded-pair oracle instead of a substring oracle.
# Caller-side subject/body truncation belongs to EMA-13, outside this test scope.
module Ema11AcceptanceAssertions
  LOCAL_PART = "maple-lantern"
  ADDRESS = "#{LOCAL_PART}@inbox.example"
  HEX_PART = "0123456789abcdef0123456789abcdef"
  PAIR_BOUNDARY = /(?<![a-z0-9_-])maple-lantern(?![a-z0-9_-])/i
  ROOT = "/api/v1/journeys"
  REJECTION = { "ok" => false, "error" => "Check the issue date, public labels, evidence and required fields." }.freeze

  # The output oracle does not call Redactor. Compaction precedes decoding on
  # every round: a percent/entity sequence may span tags and formatting spaces.
  # Nonconvergence fails instead of silently accepting a partially decoded value.
  def privacy_view(value, compact: true)
    current = value.to_s
    10.times do
      candidate = current.gsub(/<[^>]*>/m, "")
      candidate = candidate.gsub(/[[:space:]\u200b-\u200d\ufeff]/, "") if compact
      candidate = CGI.unescapeHTML(URI::DEFAULT_PARSER.unescape(candidate))
      return candidate.downcase if candidate == current

      current = candidate
    end
    raise "EMA-11 output normalization did not converge within ten rounds"
  end

  def output_strings(value)
    case value
    when Hash then value.values.flat_map { |entry| output_strings(entry) }
    when Array then value.flat_map { |entry| output_strings(entry) }
    when String then [value]
    else []
    end
  end

  def expect_private(value, forbidden: [LOCAL_PART])
    strings = [value.to_json, *output_strings(value)]
    strings.each do |string|
      [string, Nokogiri::HTML5.fragment(string).text].each do |projection|
        forbidden.each do |marker|
          expect(privacy_view(projection)).not_to include(privacy_view(marker))
        end
      end
    end
  end

  def expect_offer_preserved(value)
    expect(value).to include("15% off", "Free shipping at $75")
  end

  def valid_edition(source_id)
    {
      "title" => "An editorial review",
      "intro" => "The customer received an introductory offer.",
      "findings" => [{
        "heading" => "The first offer",
        "text" => "The message offered a saving.",
        "sources" => [source_id]
      }]
    }
  end

  def put_copy(edition, field, value)
    if %w[title intro].include?(field)
      edition[field] = value
    else
      edition.fetch("findings").first[field] = value
    end
    edition
  end

  RSpec.describe "EMA-11 readable alias privacy" do
    include Ema11AcceptanceAssertions

    describe "Journeys::AddressWords::WORDS", criterion: "EMA-11/1" do
      it "exposes exactly 2,000 distinct lowercase words including the contract pair" do
        words = Journeys::AddressWords::WORDS

        expect(words).to be_an(Array)
        expect(words.length).to eq(2_000)
        expect(words.uniq.length).to eq(2_000)
        expect(words).to all(be_a(String).and(match(/\A[a-z]+\z/)))
        expect(words).to include("maple", "lantern")
      end
    end

    describe "Journeys::Redactor", criterion: "EMA-11/2" do
      ["inbox.example", nil].each do |domain|
        context "with inbound domain #{domain.inspect}" do
          around do |example|
            previous_domain = ENV["JOURNEY_INBOUND_DOMAIN"]
            ENV["JOURNEY_INBOUND_DOMAIN"] = domain
            example.run
          ensure
            ENV["JOURNEY_INBOUND_DOMAIN"] = previous_domain
          end

          fixtures = [
            "maple-lantern", "MAPLE-LANTERN", "maple%2Dlantern",
            "maple%252Dlantern", "maple&#45;lantern", "maple&#x2d;lantern",
            "ma<b>ple</b>-la<span>ntern</span>",
            "ma<code>ple</code>-la<span>ntern</span>",
            "ma<div>ple</div>-lantern", "maple<br>-lantern",
            "maple%<b>2D</b>lantern", "maple&<b>#45;</b>lantern",
            "maple%<b> 2D</b>lantern", "maple&<b> #45;</b>lantern"
          ]

          fixtures.product(["", "@inbox.example"]).each do |marker, suffix|
            it "omits #{(marker + suffix).inspect} through clean, message and safe?" do
              input = "Offer: #{marker}#{suffix}; 15% off; Free shipping at $75"

              cleaned = Journeys::Redactor.clean(input)
              expect_private(cleaned)
              expect_offer_preserved(cleaned)
              expect(Journeys::Redactor.safe?(marker + suffix)).to be(false)

              [{ "TextBody" => input }, { "HtmlBody" => "<p>#{input}</p>" }].each do |payload|
                text, html = Journeys::Redactor.message(payload)
                expect_private([text, html])
                expect_offer_preserved(text)
                expect_offer_preserved(Nokogiri::HTML5.fragment(html).text)
              end
            end
          end
        end
      end

      it "matches vocabulary pairs beyond the named fixture, without an assignment" do
        words = Journeys::AddressWords::WORDS
        [[words.first, words.last], [words[500], words[1_500]]].each do |left, right|
          ["#{left}-#{right}", "#{right}-#{left}"].each do |pair|
            expect(Journeys::Redactor.safe?(pair)).to be(false)
            expect_private(Journeys::Redactor.clean(pair), forbidden: [pair])
            expect_private(Journeys::Redactor.message("HtmlBody" => "<p>#{pair}</p>"), forbidden: [pair])
          end
        end
      end

      it "decodes encoded domain separators as well as encoded local parts" do
        marker = "maple-lantern%2540inbox.example"
        expect(Journeys::Redactor.safe?(marker)).to be(false)
        expect_private(Journeys::Redactor.clean(marker))
        expect_private(Journeys::Redactor.message("HtmlBody" => "<p>#{marker}</p>"))
      end

      it "checks emitted alt text and aliases exposed by URL masking" do
        [
          '<img alt="maple">-lantern',
          '<span>maple-lantern</span><i>https://x.example</i>',
          '<div>see ma<br>ple-lantern now https://x.example/maple-lantern-extra</div>'
        ].each do |html|
          expect_private(Journeys::Redactor.message("HtmlBody" => html))
        end
      end

      it "does not turn a nonmatch into an alias when clipping image alt text" do
        input = %(<img alt="#{'A ' * 63}.maple-lantern-extra">)
        text, html = Journeys::Redactor.message("HtmlBody" => input)
        [text, html, Nokogiri::HTML5.fragment(html).text].each do |value|
          expect(privacy_view(value, compact: false)).not_to match(PAIR_BOUNDARY)
          expect(privacy_view(value)).not_to match(PAIR_BOUNDARY)
        end
      end

      it "redacts plain and split hexadecimal aliases through every redactor interface" do
        [HEX_PART, "ei-#{HEX_PART}", "EI-#{HEX_PART.upcase}",
         "ei-<b>#{HEX_PART[0, 8]}</b><span>#{HEX_PART[8..]}</span>"].product(["", "@inbox.example"]).each do |marker, suffix|
          input = "#{marker}#{suffix}; 15% off; Free shipping at $75"
          cleaned = Journeys::Redactor.clean(input)
          expect_private(cleaned, forbidden: [HEX_PART])
          expect_offer_preserved(cleaned)
          expect(Journeys::Redactor.safe?(marker + suffix)).to be(false)
          [{ "TextBody" => input }, { "HtmlBody" => "<p>#{input}</p>" }].each do |payload|
            text, html = Journeys::Redactor.message(payload)
            expect_private([text, html], forbidden: [HEX_PART])
            expect_offer_preserved(text)
          end
        end
      end

      %w[maple-maple 1maple-lantern _maple-lantern maple-lantern-extra maple-lantern1 maple-lantern_].each do |nonmatch|
        it "preserves the settled boundary nonmatch #{nonmatch.inspect}" do
          expect(Journeys::Redactor.clean(nonmatch)).to eq(nonmatch)
          expect(Journeys::Redactor.safe?(nonmatch)).to be(true)
          text, html = Journeys::Redactor.message("HtmlBody" => "<p>#{nonmatch}</p>")
          expect(privacy_view(text)).to include(nonmatch)
          expect(privacy_view(Nokogiri::HTML5.fragment(html).text)).to include(nonmatch)
        end

        it "still redacts a full email whose local part is the bare nonmatch #{nonmatch.inspect}" do
          address = "#{nonmatch}@inbox.example"
          expect(Journeys::Redactor.safe?(address)).to be(false)
          expect_private(Journeys::Redactor.clean(address), forbidden: [address, nonmatch])
          expect_private(Journeys::Redactor.message("HtmlBody" => "<p>#{address}</p>"), forbidden: [address, nonmatch])
        end
      end

      {
        '<span>1</span><b>maple-lantern</b>' => "1maple-lantern",
        '<span>_</span><b>maple-lantern</b>' => "_maple-lantern",
        '<b>maple-lantern</b><i>-extra</i>' => "maple-lantern-extra",
        '<span>1</span><b>maple-lantern</b><i>https://x.example</i>' => "1maple-lantern"
      }.each do |input, nonmatch|
        it "keeps the nonmatch boundary across inline nodes in #{input.inspect}" do
          text, html = Journeys::Redactor.message("HtmlBody" => input)
          expect(privacy_view(text)).to include(nonmatch)
          expect(privacy_view(Nokogiri::HTML5.fragment(html).text)).to include(nonmatch)
        end
      end

      it "preserves offers and a permitted nonmatch beside an actual alias" do
        input = "maple-lantern; maple-lantern-extra; 15% off; Free shipping at $75"
        cleaned = Journeys::Redactor.clean(input)
        text, html = Journeys::Redactor.message("HtmlBody" => "<p>#{input}</p>")

        [cleaned, text, Nokogiri::HTML5.fragment(html).text].each do |value|
          expect(value).to include("maple-lantern-extra")
          expect_offer_preserved(value)
          expect(value).not_to eq("[redacted]")
          expect(privacy_view(value, compact: false)).not_to match(PAIR_BOUNDARY)
          expect(privacy_view(value)).not_to match(PAIR_BOUNDARY)
        end
      end

      it "keeps a field-length cut from exposing an alias at the end of a message" do
        input = ("X " * 14_993) + ".maple-lantern-extra"
        text, html = Journeys::Redactor.message("TextBody" => input)
        [text, html, Nokogiri::HTML5.fragment(html).text].each do |value|
          expect(privacy_view(value, compact: false)).not_to match(PAIR_BOUNDARY)
          expect(privacy_view(value)).not_to match(PAIR_BOUNDARY)
        end

        # PR7: renderer spacing plus the cut can expose a second occurrence of a
        # pair name already visible elsewhere. Checking only unique names misses it.
        html = '<span>1</span><b>maple-lantern</b><span>' +
          ("X " * 14_985) + ".maple-lantern-extra</span>"
        text, clean_html = Journeys::Redactor.message("HtmlBody" => html)
        [text, Nokogiri::HTML5.fragment(clean_html).text].each do |value|
          expect(privacy_view(value, compact: false)).not_to match(/\.maple-lantern\z/)
          expect(privacy_view(value)).not_to match(/\.maple-lantern\z/)
        end
      end
    end

    describe "Journeys::Edition.validate", criterion: "EMA-11/4" do
      %w[title intro heading text].product(["maple-lantern", "maple-lantern@inbox.example"]).each do |field, marker|
        it "rejects unsafe generated #{field} containing #{marker.inspect}" do
          edition = put_copy(valid_edition(123), field, "Copy #{marker}")
          expect { Journeys::Edition.validate(edition, [123]) }.to raise_error(Journeys::Edition::Invalid)
        end
      end

      it "accepts ordinary generated prose and its valid evidence citation" do
        edition = valid_edition(123)
        # Criterion 4 does not prohibit metadata alongside the accepted copy.
        expect(Journeys::Edition.validate(edition, [123])).to include(edition)
      end
    end
  end

  RSpec.describe "EMA-11 journey privacy at public request boundaries", type: :request do
    include Ema11AcceptanceAssertions
    include ActiveJob::TestHelper
    fixtures :accounts, :users

    let(:staff) { users(:admin_user) }
    let(:headers) { { "Authorization" => "Bearer #{staff.generate_api_key!}" } }
    let(:hook_headers) do
      { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("postmark", "ema11-hook-secret") }
    end
    let(:report) do
      staff.account.journey_reports.create!(brand: "Ridge Goods", slug: "ema11-privacy", week_of: JourneyReport.current_week)
    end
    let(:profile) { report.profiles.create!(label: "Subscriber", address_digest: JourneyProfile.digest(ADDRESS)) }
    let(:split_hex) { "ei-<b>#{HEX_PART[0, 8]}</b><span>#{HEX_PART[8..]}</span>" }
    let(:evidence_markers) do
      [ADDRESS, "MAPLE-LANTERN", "maple%252Dlantern", "maple&#45;lantern",
       "ma<b>ple</b>-la<span>ntern</span>", "ma<b>ple</b>-la<span>ntern</span>@inbox.example",
       "maple%<b> 2D</b>lantern", "maple&<b> #45;</b>lantern", split_hex].join("; ")
    end
    let(:mail) do
      {
        "OriginalRecipient" => ADDRESS,
        "From" => "ema11-sender@sender.example",
        "To" => ADDRESS,
        "MessageID" => "ema11-message-canary",
        "Subject" => "#{evidence_markers}; 15% off; Free shipping at $75",
        "TextBody" => "#{evidence_markers}; 15% off; Free shipping at $75; TEXT_CANARY_EMA11",
        "HtmlBody" => "<p>#{evidence_markers}; 15% off; Free shipping at $75; HTML_CANARY_EMA11</p>",
        "Headers" => [{ "Name" => "To", "Value" => ADDRESS }],
        "Attachments" => [{ "Name" => "fixture.txt", "Content" => "ATTACHMENT_CANARY_EMA11" }]
      }
    end

    around do |example|
      keys = %w[JOURNEY_INBOUND_DOMAIN POSTMARK_INBOUND_SECRET JOURNEYS_PAID_ONLY]
      previous = ENV.to_h.slice(*keys)
      ENV.update("JOURNEY_INBOUND_DOMAIN" => "inbox.example", "POSTMARK_INBOUND_SECRET" => "ema11-hook-secret", "JOURNEYS_PAID_ONLY" => "false")
      travel_to(Time.find_zone!(JourneyReport::ZONE).local(2026, 12, 14, 9, 15))
      example.run
    ensure
      travel_back
      keys.each { |key| ENV[key] = previous[key] }
    end

    # Extends EMA-3's pinned base log capture. No request/logger behavior is mocked.
    def capture_log
      output = StringIO.new
      logger = ActiveSupport::Logger.new(output)
      logger.level = Logger::INFO
      Rails.logger.broadcast_to(logger)
      begin
        yield
      ensure
        Rails.logger.stop_broadcasting_to(logger)
      end
      output.string
    end

    def expect_request_log(log, path:, status:, forbidden: [])
      expect(log).not_to be_empty
      expect(log).to match(/Started POST "#{Regexp.escape(path)}"/)
      expect(log).to match(/Completed #{status}\b/)
      expect(log).to include("Parameters:", "[FILTERED]")
      forbidden.each { |marker| expect(log).not_to include(marker) }
      expect_private(log, forbidden: [LOCAL_PART, HEX_PART, *forbidden])
    end

    def expect_success
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch("ok")).to be(true)
      response.parsed_body.fetch("result")
    end

    def expect_rejection
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body).to eq(REJECTION)
      expect_private(response.parsed_body)
    end

    def receive_mail
      profile
      post "/webhooks/postmark", params: mail, headers: hook_headers, as: :json
      expect(response).to have_http_status(:ok)
      profile.events.email.sole
    end

    def generate_draft(event)
      client = instance_double(Ai::Clients::RubyLLM, ask: valid_edition(event.id).to_json)
      allow(Ai::Client).to receive(:from_prompt).and_return(client)
      perform_enqueued_jobs(only: JourneyEditionJob) do
        post "#{ROOT}/#{report.id}/transition", params: { operation: "generate" }, headers: headers, as: :json
      end
      expect_success
      expect(report.reload).to be_draft
    end

    def capture_with_ferrum(event)
      documents = []
      frame = instance_double(Ferrum::Frame)
      page = instance_double(Ferrum::Page, main_frame: frame)
      browser = instance_double(Ferrum::Browser, create_page: page)
      allow(Ferrum::Browser).to receive(:new).and_return(browser)
      allow(frame).to receive(:content=) { |document| documents << document }
      allow(page).to receive(:command)
      allow(page).to receive(:evaluate).and_return(1_300)
      allow(page).to receive(:resize)
      allow(page).to receive(:screenshot).and_return(Base64.strict_encode64("synthetic offline frame"))
      allow(browser).to receive(:quit)

      Journeys::Capture.call(event)

      expect(documents).not_to be_empty
      expect(event.reload.frame).to be_present
      documents.each do |document|
        expect_private(document, forbidden: [LOCAL_PART, HEX_PART])
        expect_offer_preserved(Nokogiri::HTML5.fragment(document).text)
      end
      expect_private(Journeys::Capture.document(event), forbidden: [LOCAL_PART, HEX_PART])
    end

    describe "POST /webhooks/postmark", criterion: "EMA-11/3,5" do
      context "with valid webhook authentication" do
        it "stores scrubbed evidence and omits mail markers from a real successful request log" do
          profile
          log = capture_log do
            expect { post "/webhooks/postmark", params: mail, headers: hook_headers, as: :json }
              .to change(profile.events, :count).by(1)
          end
          expect(response).to have_http_status(:ok)
          event = profile.events.email.sole
          expect_private([event.subject, event.body, event.clean_html], forbidden: [LOCAL_PART, HEX_PART])
          expect_offer_preserved(event.subject)
          expect_offer_preserved(event.body)
          expect_offer_preserved(Nokogiri::HTML5.fragment(event.clean_html).text)
          expect_request_log(log, path: "/webhooks/postmark", status: 200, forbidden: [
            ADDRESS, mail.fetch("From"), mail.fetch("MessageID"), "TEXT_CANARY_EMA11",
            "HTML_CANARY_EMA11", "ATTACHMENT_CANARY_EMA11", "ema11-hook-secret",
            hook_headers.fetch("Authorization").split.last
          ])
          capture_with_ferrum(event)
        end
      end

      context "without webhook authentication" do
        it "returns 401 without evidence writes and filters the rejected delivery log" do
          profile
          log = capture_log do
            expect { post "/webhooks/postmark", params: mail, as: :json }
              .not_to change(profile.events, :count)
          end
          expect(response).to have_http_status(:unauthorized)
          expect_request_log(log, path: "/webhooks/postmark", status: 401, forbidden: [
            ADDRESS, mail.fetch("From"), mail.fetch("MessageID"), "TEXT_CANARY_EMA11",
            "HTML_CANARY_EMA11", "ATTACHMENT_CANARY_EMA11"
          ])
        end
      end
    end

    describe "POST /api/v1/journeys and /:id/profile", criterion: "EMA-11/4,5" do
      context "as staff" do
        ["maple-lantern", "maple-lantern@inbox.example"].each do |marker|
          it "rejects brand #{marker.inspect} without persistence, reflection or log disclosure" do
            path = ROOT
            week = report.week_of + 7.days
            log = capture_log do
              expect { post path, params: { brand: marker, week_of: week.iso8601 }, headers: headers, as: :json }
                .not_to change(staff.account.journey_reports, :count)
            end
            expect_rejection
            expect_request_log(log, path: path, status: 422, forbidden: [marker])
          end

          it "rejects label #{marker.inspect} without persistence, reflection or log disclosure" do
            path = "#{ROOT}/#{report.id}/profile"
            log = capture_log do
              expect { post path, params: { label: marker }, headers: headers, as: :json }
                .not_to change(report.profiles, :count)
            end
            expect_rejection
            expect_request_log(log, path: path, status: 422, forbidden: [marker])
          end
        end

        it "discloses the provisioned address once and keeps it out of logs and later responses" do
          path = "#{ROOT}/#{report.id}/profile"
          log = capture_log { post path, params: { label: "New subscriber" }, headers: headers, as: :json }
          result = expect_success
          expect(result).to include("id", "label" => "New subscriber", "address" => a_kind_of(String))
          address = result.fetch("address")
          local_part, domain = address.split("@", 2)
          expect(local_part).to be_present
          expect(domain).to eq("inbox.example")
          expect_request_log(log, path: path, status: 200, forbidden: [address, local_part])

          [ROOT, "#{ROOT}/#{report.id}"].each do |route|
            get route, headers: headers
            expect_success
            expect_private(response.parsed_body, forbidden: [LOCAL_PART, address, local_part])
          end

          post "#{ROOT}/#{report.id}/event", params: {
            profile_id: result.fetch("id"), kind: "cart", subject: "Added an item #{address}",
            body: "Cart activity #{local_part}", occurred_at: Time.current.iso8601
          }, headers: headers, as: :json
          observation = expect_success
          expect_private(response.parsed_body, forbidden: [LOCAL_PART, address, local_part])
          stored = report.profiles.find(result.fetch("id")).events.find(observation.fetch("id"))
          expect_private([stored.subject, stored.body], forbidden: [LOCAL_PART, address, local_part])

          generate_draft(receive_mail)
          edition = report.reload.edition.deep_dup
          edition["title"] = "A reviewed customer journey"
          patch "#{ROOT}/#{report.id}", params: { edition: edition }, headers: headers, as: :json
          expect_success
          expect_private(response.parsed_body, forbidden: [LOCAL_PART, address, local_part, HEX_PART])

          post "#{ROOT}/#{report.id}/transition", params: { operation: "withdraw" }, headers: headers, as: :json
          expect_success
          expect_private(response.parsed_body, forbidden: [LOCAL_PART, address, local_part])
        end
      end
    end

    describe "PATCH /api/v1/journeys/:id", criterion: "EMA-11/4,5" do
      context "as staff with a generated draft" do
        before { generate_draft(receive_mail) }

        %w[title intro heading text].product(["maple-lantern", "maple-lantern@inbox.example"]).each do |field, marker|
          it "rejects #{field} containing #{marker.inspect} and retains the prior edition" do
            prior = report.reload.edition.deep_dup
            edition = prior.deep_dup
            edition["title"] = "TITLE_CANARY_EMA11"
            edition["intro"] = "INTRO_CANARY_EMA11"
            edition["findings"].first["heading"] = "HEADING_CANARY_EMA11"
            edition["findings"].first["text"] = "TEXT_CANARY_EMA11"
            put_copy(edition, field, "#{marker} FIELD_CANARY_EMA11")
            log = capture_log do
              patch "#{ROOT}/#{report.id}", params: { edition: edition }, headers: headers, as: :json
            end

            expect_rejection
            expect(report.reload.edition).to eq(prior)
            expect_private(report.edition)
            expect(log).not_to be_empty
            expect(log).to match(/Started PATCH "#{Regexp.escape("#{ROOT}/#{report.id}")}"/)
            expect(log).to match(/Completed 422\b/)
            expect(log).to include("Parameters:", "[FILTERED]")
            [marker, "TITLE_CANARY_EMA11", "INTRO_CANARY_EMA11", "HEADING_CANARY_EMA11",
             "TEXT_CANARY_EMA11", "FIELD_CANARY_EMA11"].each { |value| expect(log).not_to include(value) }
            expect_private(log)
          end
        end

        it "accepts a safe complete edit and returns an alias-free show result" do
          edition = report.reload.edition.deep_dup
          edition["title"] = "A reviewed customer journey"
          patch "#{ROOT}/#{report.id}", params: { edition: edition }, headers: headers, as: :json
          result = expect_success
          expect(report.reload.edition.fetch("title")).to eq(edition.fetch("title"))
          expect(result.fetch("edition").fetch("title")).to eq(edition.fetch("title"))
          expect_private(response.parsed_body, forbidden: [LOCAL_PART, HEX_PART])
        end
      end
    end

    describe "POST /:id/event, GET index/show and authenticated GET /reports/:slug", criterion: "EMA-11/3,4" do
      context "as staff reviewing and publishing synthetic evidence" do
        it "keeps evidence private through observation, show, edition, transition and report rendering" do
          email = receive_mail
          capture_with_ferrum(email)
          other_profile = report.profiles.create!(label: "Cart visitor", address_digest: JourneyProfile.digest("lantern-maple@inbox.example"))
          observations = []
          [
            ["Chronology later", "2026-12-14T08:30:00-05:00"],
            ["Chronology earlier", "2026-12-14T08:00:00-05:00"],
            ["Chronology same time", "2026-12-14T08:30:00-05:00"]
          ].each do |subject, occurred_at|
            post "#{ROOT}/#{report.id}/event", params: {
              profile_id: profile.id, kind: "cart", subject: "#{subject}: #{evidence_markers}",
              body: "#{evidence_markers}; 15% off; Free shipping at $75", occurred_at: occurred_at
            }, headers: headers, as: :json
            result = expect_success
            expect(result.fetch("id")).to be_present
            expect_private(response.parsed_body, forbidden: [LOCAL_PART, HEX_PART])
            event = profile.events.find(result.fetch("id"))
            expect_private([event.subject, event.body], forbidden: [LOCAL_PART, HEX_PART])
            expect_offer_preserved(event.body)
            observations << event
          end

          older = staff.account.journey_reports.create!(brand: "Earlier issue", slug: "ema11-earlier", week_of: report.week_of - 7.days)
          get ROOT, headers: headers
          index = expect_success
          expect_private(response.parsed_body, forbidden: [LOCAL_PART, "lantern-maple", HEX_PART])
          dates = index.map { |entry| entry.fetch("week_of") }
          expect(dates).to eq(dates.sort.reverse)
          expect(index.map { |entry| entry.fetch("id") }).to include(report.id, older.id)

          get "#{ROOT}/#{report.id}", headers: headers
          shown = expect_success
          expect_private(response.parsed_body, forbidden: [LOCAL_PART, "lantern-maple", HEX_PART])
          expect(shown.fetch("profiles").map { |entry| entry.fetch("id") }).to eq([profile.id, other_profile.id].sort)
          expected_ids = (observations + [email]).sort_by { |event| [event.occurred_at, event.id] }.map(&:id)
          expect(shown.fetch("events").map { |entry| entry.fetch("id") }).to eq(expected_ids)

          generate_draft(email)
          expect_private(report.reload.edition, forbidden: [LOCAL_PART, "lantern-maple", HEX_PART])
          %w[approve publish].each do |operation|
            post "#{ROOT}/#{report.id}/transition", params: { operation: operation }, headers: headers, as: :json
            expect_success
            expect_private(response.parsed_body, forbidden: [LOCAL_PART, "lantern-maple", HEX_PART])
          end
          expect(report.reload).to be_published

          sign_in_as(users(:regular_user))
          get "/reports/#{report.slug}"
          expect(response).to have_http_status(:ok)
          expect_private(response.body, forbidden: [LOCAL_PART, "lantern-maple", HEX_PART])
          expect(response.body).to include("An editorial review", "Chronology earlier", "Chronology later", "Chronology same time")
          positions = ["Chronology earlier", "Chronology later", "Chronology same time"].map { |marker| response.body.index(marker) }
          expect(positions).to all(be_a(Integer))
          expect(positions).to eq(positions.sort)
        end
      end
    end
  end
end
