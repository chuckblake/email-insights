# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin journey events", type: :request do
  fixtures :accounts, :users

  let(:inbound_domain) { "inbox.example" }
  let(:tracking_address) { "maple-lantern@#{inbound_domain}" }
  let(:receipt_time) { Time.iso8601("2026-12-20T08:09:10.456-05:00") }

  def sign_in_staff
    users(:regular_user).update!(role: :user, staff: true)
    sign_in_as(users(:regular_user))
  end

  def create_report(account: accounts(:default_account), status: :collecting)
    @report_number = @report_number.to_i + 1
    account.journey_reports.create!(brand: "Outdoors", status:, slug: "admin-mail-#{@report_number}",
      week_of: Date.new(2096, 1, 1).beginning_of_week(:monday) + @report_number.weeks)
  end

  def create_profile(report, label: "Newsletter", address: tracking_address)
    report.profiles.create!(label:, address_digest: JourneyProfile.digest(address))
  end

  def create_email(profile, subject: "Private subject", body: "Private text", clean_html: nil, occurred_at: receipt_time)
    profile.events.create!(kind: :email, subject:, body:, clean_html:, occurred_at:, delivery_digest: SecureRandom.hex(32))
  end

  def create_event(profile, kind:, subject:, occurred_at: receipt_time)
    profile.events.create!(kind:, subject:, occurred_at:)
  end

  describe "GET /admin/journey_profiles/:journey_profile_id/events" do
    let(:report) { create_report(account: accounts(:other_account)) }
    let(:profile) { create_profile(report, label: "History recipient") }

    def expect_history_denied
      email = create_email(profile)
      get admin_journey_profile_events_path(profile)

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq("Not authorized.")
      expect(response.body).not_to include(profile.label, email.subject, email.body, profile.address_digest,
        email.delivery_digest, tracking_address)
      expect(Nokogiri::HTML5(response.body).css(".admin-table__row")).to be_empty
    end

    context "as a guest" do
      it "redirects without disclosing the history" do
        expect_history_denied
      end
    end

    context "as a non-staff member" do
      %i[user admin].each do |role|
        it "refuses the #{role} role without disclosing the history" do
          users(:regular_user).update!(role:, staff: false)
          sign_in_as(users(:regular_user))
          expect_history_denied
        end
      end
    end

    context "as staff without the admin role" do
      before { sign_in_staff }

      let(:frame_selector) { "turbo-frame#admin_journey_events_table" }

      def history_page(path = admin_journey_profile_events_path(profile), headers: {})
        get path, headers: headers
        expect(response).to have_http_status(:ok)
        page = Nokogiri::HTML5(response.body)
        expect(page.at_css(frame_selector)).to be_present
        page
      end

      def rows(page)
        page.css("#{frame_selector} .admin-table__row").map do |row|
          row.css(".admin-table__cell").map { |cell| cell.text.squish }
        end
      end

      def expected_rows(events)
        events.map { |event| [event.occurred_at.utc.iso8601, event.kind, event.subject] }
      end

      %i[default_account other_account].product(%i[collecting published withdrawn]).each do |account, status|
        it "opens a #{status} history in #{account}" do
          target = create_profile(create_report(account: accounts(account), status:))
          email = create_email(target)

          page = history_page(admin_journey_profile_events_path(target))

          expect(page.at_css("h1").text.squish).to eq(target.label)
          expect(rows(page)).to eq(expected_rows([email]))
        end
      end

      it "shows only this profile's events by descending time and then descending ID across all seven kinds" do
        registration = create_event(profile, kind: :registration, subject: "Registered", occurred_at: receipt_time - 2.days)
        click = create_event(profile, kind: :click, subject: "Clicked an offer")
        newest = create_email(profile, subject: "Newest receipt", occurred_at: receipt_time + 1.day)
        browse = create_event(profile, kind: :browse, subject: "Browsed", occurred_at: receipt_time - 1.day)
        cart = create_event(profile, kind: :cart, subject: "Added to cart", occurred_at: receipt_time - 1.hour)
        gap = create_event(profile, kind: :gap, subject: "Observed a gap", occurred_at: receipt_time - 3.days)
        website = create_event(profile, kind: :website, subject: "Viewed the website")
        sibling = create_profile(report, label: "Checkout", address: "checkout@inbox.example")
        other = create_profile(create_report, address: "other@inbox.example")
        create_email(sibling, subject: "Private sibling receipt")
        create_email(other, subject: "Private other report receipt")

        page = history_page

        expect(page.at_css("h1").text.squish).to eq(profile.label)
        headers = page.css("#{frame_selector} .admin-table__header-cell")
        expect(headers.map { |cell| cell.text.squish }).to eq(%w[Time Kind Subject])
        expect(rows(page)).to eq(expected_rows([newest, website, click, cart, browse, registration, gap]))
        expect(rows(page)[1].first).to eq("2026-12-20T13:09:10Z")
        expect(response.body).not_to include("Private sibling receipt", "Private other report receipt")
      end

      it "includes events outside the published edition" do
        selected = create_email(profile, occurred_at: receipt_time - 1.hour)
        unselected = create_event(profile, kind: :cart, subject: "Observation outside the edition")
        report.update!(status: :published, published_at: receipt_time, edition: { "event_ids" => [selected.id] })

        expect(rows(history_page)).to eq(expected_rows([unselected, selected]))
      end

      it "shows the label and no rows for an empty profile even when a sibling has mail" do
        sibling = create_profile(report, label: "Checkout", address: "checkout@inbox.example")
        email = create_email(sibling)

        page = history_page

        expect(page.at_css("h1").text.squish).to eq(profile.label)
        expect(page.css(".admin-table__row")).to be_empty
        expect(page.at_css("#{frame_selector} .admin-table__empty").text).to include("No events")
        expect(response.body).not_to include(email.subject)
      end

      it "pages 21 tied emails by descending ID with entry counts and a full-page detail link on page two" do
        emails = Array.new(21) { |index| create_email(profile, subject: "Paged receipt #{index + 1}") }

        page_one = history_page

        expect(rows(page_one)).to eq(expected_rows(emails.reverse.first(20)))
        frame = page_one.at_css(frame_selector)
        expect(frame.text.squish).to match(/\b1\s*[-–]\s*20 of 21\b/)
        link = frame.at_css('nav[aria-label="Pagination"] a[href$="?page=2"]')
        expect(link).to be_present
        expect(link["data-turbo-action"]).to eq("advance")

        page_two = history_page(link["href"], headers: { "Turbo-Frame" => "admin_journey_events_table" })

        expect(rows(page_two)).to eq(expected_rows([emails.first]))
        frame = page_two.at_css(frame_selector)
        expect(frame.text.squish).to match(/\b21\s*[-–]\s*21 of 21\b/)
        subject_link = frame.css(".admin-table__cell")[2].at_css("a")
        expect(subject_link["href"]).to eq(admin_journey_profile_event_path(profile, emails.first))
        expect(subject_link["data-turbo-frame"]).to eq("_top")
      end

      it "escapes the complete subjects and links only the email to its matching detail outside the frame" do
        subject = "Offer <em>now</em> & more " + ("Complete stored copy " * 8) + "final words"
        email = create_email(profile, subject:)
        observations = %i[registration browse cart click website gap].map do |kind|
          create_event(profile, kind:, subject: "#{kind} <em>plain subject</em> & more")
        end

        page = history_page

        expect(rows(page)).to eq(expected_rows(observations.reverse + [email]))
        subjects = page.css("#{frame_selector} .admin-table__row .admin-table__cell:last-child")
        expect(subjects.css("em")).to be_empty
        expect(subjects.css("a").size).to eq(1)
        link = subjects.last.at_css("a")
        expect(link.text.squish).to eq(email.subject)
        expect(link["href"]).to eq(admin_journey_profile_event_path(profile, email))
        expect(link["data-turbo-frame"]).to eq("_top")

        get link["href"]
        expect(response).to have_http_status(:ok)
        expect(Nokogiri::HTML5(response.body).at_css("h1").text).to eq(email.subject)
      end

      { readable: "maple-lantern", legacy: "ei-0123456789abcdef0123456789abcdef" }.each do |type, local_part|
        it "shows scrubbed subjects without the #{type} address, digests or message content" do
          address = "#{local_part}@#{inbound_domain}"
          target = create_profile(report, address:)
          email = create_email(target, subject: "Scrubbed [redacted] receipt", clean_html: "<p>Private formatting</p>")

          page = history_page(admin_journey_profile_events_path(target))

          expect(rows(page)).to eq(expected_rows([email]))
          expect(response.body).not_to include(address, local_part, inbound_domain, target.address_digest,
            email.delivery_digest, email.body, "Private formatting")
        end
      end

      it "returns 404 without private content for a missing profile" do
        email = create_email(profile)
        get admin_journey_profile_events_path(JourneyProfile.maximum(:id) + 1)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(profile.label, email.subject, email.body)
      end

      it "repeats reads without caching the history, changing records or offering write controls" do
        email = create_email(profile)

        expect do
          2.times do
            page = history_page
            expect(response.headers["Cache-Control"]).to eq("private, no-store")
            expect(page.css('head meta[name="turbo-cache-control"][content="no-cache"]').size).to eq(1)
            content = page.at_css("main.admin-content")
            expect(content.css("form, button, input, [data-turbo-method], [data-method]:not([data-method='get'])")).to be_empty
          end
        end.not_to change {
          [
            JourneyReport.count, JourneyProfile.count, JourneyEvent.count, JourneyFrame.count, JourneyAddressReservation.count,
            report.reload.attributes, profile.reload.attributes, email.reload.attributes, profile.events.order(:id).ids
          ]
        }
      end
    end
  end

  describe "GET /admin/journey_profiles/:journey_profile_id/events/:id" do
    let(:report) { create_report }
    let(:profile) { create_profile(report) }

    def expect_denied
      email = create_email(profile, clean_html: "<p>Private formatting</p>")
      get admin_journey_profile_event_path(profile, email)

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq("Not authorized.")
      expect(response.body).not_to include(email.subject, email.body, "Private formatting",
        profile.address_digest, email.delivery_digest)
    end

    context "as a guest" do
      it "redirects without disclosing the email" do
        expect_denied
      end
    end

    context "as a non-staff member" do
      it "redirects without disclosing the email" do
        sign_in_as(users(:regular_user))
        expect_denied
      end
    end

    context "as an admin without staff status" do
      it "redirects without disclosing the email" do
        users(:admin_user).update!(staff: false)
        sign_in_as(users(:admin_user))
        expect_denied
      end
    end

    context "as staff without the admin role" do
      before { sign_in_staff }

      def email_page(email)
        get admin_journey_profile_event_path(email.journey_profile, email)
        expect(response).to have_http_status(:ok)
        Nokogiri::HTML5(response.body)
      end

      def ingest_email(profile, subject:, html:)
        previous_domain = ENV["JOURNEY_INBOUND_DOMAIN"]
        ENV["JOURNEY_INBOUND_DOMAIN"] = inbound_domain
        result = Journeys::Inbound.call(
          "OriginalRecipient" => tracking_address, "MessageID" => SecureRandom.uuid,
          "Subject" => subject, "HtmlBody" => html
        )
        expect(result).to eq(:ok)
        profile.events.email.sole
      ensure
        ENV["JOURNEY_INBOUND_DOMAIN"] = previous_domain
      end

      def frame_source(page)
        frames = page.css("iframe")
        expect(frames.size).to eq(1)
        frame = frames.first
        expect(frame["title"]).to eq("Cleaned email")
        expect(frame["sandbox"]).to eq("")
        expect(frame["src"]).to be_nil
        expect(frame["srcdoc"]).to be_present
        frame["srcdoc"]
      end

      %i[default_account other_account].product(%i[collecting withdrawn]).each do |account, status|
        it "reads the selected email from a #{status} report in #{account}" do
          target = create_profile(create_report(account: accounts(account), status:))
          create_email(target, subject: "Earlier message", body: "Earlier text")
          email = create_email(target)
          create_email(target, subject: "Later message", body: "Later text")

          page = email_page(email)

          expect(page.at_css("h1").text).to eq(email.subject)
          expect(page.at_css("#journey-event-body").text).to eq(email.body)
          expect(response.body).not_to include("Earlier message", "Earlier text", "Later message", "Later text")
        end
      end

      it "shows the escaped subject, complete stored text and UTC receipt time to the second" do
        body = "<strong>Literal offer</strong> & savings.\n" + ("Complete stored prose. " * 30) +
          "\n</iframe><script id=\"text-breakout\">bad()</script> FINAL TEXT"
        email = create_email(profile, subject: "Offer <em>as text</em> & details", body:, clean_html: nil)

        page = email_page(email)

        expect(body.length).to be > 260
        expect(page.at_css("h1").text).to eq(email.subject)
        expect(page.css("h1 em")).to be_empty
        expect(page.at_css("#journey-event-body").text).to eq(body)
        expect(page.css("#journey-event-body > *, #text-breakout, iframe")).to be_empty
        expect(response.body).to include("&lt;strong&gt;Literal offer&lt;/strong&gt; &amp; savings.")
        time = page.at_css("time#journey-event-time")
        expect(time.text).to eq("2026-12-20T13:09:10Z")
        expect(time["datetime"]).to eq(time.text)
      end

      { null: nil, empty: "", whitespace: "  \n\t" }.each do |description, html|
        it "keeps the text and omits the frame for #{description} HTML" do
          email = create_email(profile, clean_html: html)
          page = email_page(email)

          expect(page.at_css("#journey-event-body").text).to eq(email.body)
          expect(page.css("iframe")).to be_empty
        end
      end

      it "keeps ingested formatting inside a sandbox with the policy ahead of the message" do
        email = ingest_email(profile, subject: "Formatted offer", html: <<~HTML)
          <h2 style="color:#abcd12" onclick="marker()">Formatted heading</h2>
          <p><b>Bold offer</b> and ordinary prose.</p>
          <table><tbody><tr><td>Offer detail</td></tr></tbody></table>
          <script>marker()</script><img src="https://pixel.invalid/id" width="1" height="1">
          <p>&quot;&gt;&lt;/iframe&gt;&lt;script id=&quot;encodedBreakout&quot;&gt;escapedMarker()&lt;/script&gt;</p>
        HTML

        page = email_page(email)
        expect(page.at_css("#journey-event-body").text).to eq(email.body)
        source = frame_source(page)
        document = Nokogiri::HTML5(source)
        policy = %(<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">)
        expect(source).to include(policy, email.clean_html)
        expect(source.index(policy)).to be < source.index(email.clean_html)
        expect(document.at_css('head meta[http-equiv="Content-Security-Policy"]')["content"])
          .to eq("default-src 'none'; style-src 'unsafe-inline'")

        heading = document.at_css("h2")
        expect(heading.text.strip).to eq("Formatted heading")
        expect(heading["style"]).to include("color:#abcd12")
        expect(document.at_css("b").text.strip).to eq("Bold offer")
        expect(document.at_css("table td").text.strip).to eq("Offer detail")
        expect(document.css("script, img, iframe, object, embed, [src], [href], [srcset]")).to be_empty
        expect(document.xpath("//@*").map(&:name).grep(/\Aon/i)).to be_empty
        expect(source).not_to include("pixel.invalid", "marker()")

        expect(page.css("h2").map { |node| node.text.strip }).not_to include("Formatted heading")
        expect(page.css("#encodedBreakout")).to be_empty
        expect(page.css("script").map(&:text).join).not_to include("marker()", "escapedMarker()")
        expect(response.body).to include("&lt;h2")
      end

      it "contains quotes and closing tags even if the stored markup itself is hostile" do
        html = %("><script id="breakout">escapeAdmin()</script></iframe><p id="outside">Boundary</p><iframe src=//e.invalid>)
        email = create_email(profile, subject: "</title><script>escapeTitle()</script>", clean_html: html)

        page = email_page(email)
        source = frame_source(page)

        expect(source).to include(html)
        expect(source.rstrip).to end_with("</body></html>")
        expect(page.at_css("head title").text).to eq("#{email.subject} - Admin")
        expect(page.at_css("h1").text).to eq(email.subject)
        expect(page.css("#breakout, #outside")).to be_empty
        expect(page.css("script").map(&:text).join).not_to include("escapeAdmin()", "escapeTitle()")
      end

      it "shows the scrubbed subject and offer without the repeated tracking address or either digest" do
        email = ingest_email(profile, subject: "Private offer for #{tracking_address}",
          html: "<p>15% off for #{tracking_address}. Free shipping at $75.</p>")

        page = email_page(email)
        expect(page.at_css("h1").text).to eq(email.subject)
        expect(email.subject).to include("[redacted]")
        expect(page.at_css("#journey-event-body").text).to eq(email.body)
        expect(email.body).to include("[redacted]", "15% off", "Free shipping at $75")
        source = frame_source(page)
        document = Nokogiri::HTML5(source)
        expect(document.at_css("header").text).to eq(email.subject)
        expect(document.at_css("p").text).to include("[redacted]", "15% off", "Free shipping at $75")
        [response.body, source, document.text].each do |output|
          expect(output.downcase).not_to include(tracking_address, "maple-lantern", inbound_domain,
            profile.address_digest, email.delivery_digest)
        end
      end

      it "prevents HTTP and Turbo caching" do
        page = email_page(create_email(profile))

        expect(response.headers["Cache-Control"]).to eq("private, no-store")
        expect(page.css('head meta[name="turbo-cache-control"][content="no-cache"]').size).to eq(1)
      end

      it "returns 404 for a missing profile" do
        email = create_email(profile)
        get admin_journey_profile_event_path(JourneyProfile.maximum(:id) + 1, email)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(email.subject, email.body)
      end

      it "returns 404 for a missing event" do
        email = create_email(profile)
        get admin_journey_profile_event_path(profile, JourneyEvent.maximum(:id) + 1)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(email.subject, email.body)
      end

      it "returns 404 for another profile's email on the same report" do
        other = create_profile(report, label: "Checkout", address: "another@inbox.example")
        email = create_email(other)
        get admin_journey_profile_event_path(profile, email)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(email.subject, email.body)
      end

      it "returns 404 for a non-email event on the requested profile" do
        cart = profile.events.create!(kind: :cart, subject: "Private cart", body: "Cart evidence", occurred_at: Time.current)
        get admin_journey_profile_event_path(profile, cart)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(cart.subject, cart.body)
      end

      it "repeats reads without changing records or offering write controls" do
        email = create_email(profile, clean_html: "<p>Offer</p>")

        expect do
          2.times do
            content = email_page(email).at_css("main.admin-content")
            expect(content.css("form, button, input, [data-turbo-method], [data-method]:not([data-method='get'])")).to be_empty
          end
        end.not_to change {
          [
            JourneyReport.count, JourneyProfile.count, JourneyEvent.count, JourneyFrame.count, JourneyAddressReservation.count,
            report.reload.attributes, profile.reload.attributes, email.reload.attributes, profile.events.order(:id).ids
          ]
        }
      end
    end
  end

  describe "write requests to /admin/journey_profiles/:journey_profile_id/events" do
    %i[post put patch delete].each do |method|
      it "does not route #{method.to_s.upcase} to the collection" do
        path = admin_journey_profile_events_path(1)
        expect(path).to eq("/admin/journey_profiles/1/events")
        expect { Rails.application.routes.recognize_path(path, method:) }.to raise_error(ActionController::RoutingError)
      end
    end

    it "does not route mutations to an individual event" do
      path = admin_journey_profile_event_path(1, 2)
      expect(path).to eq("/admin/journey_profiles/1/events/2")
      %i[post put patch delete].each do |method|
        expect { Rails.application.routes.recognize_path(path, method:) }.to raise_error(ActionController::RoutingError)
      end
    end
  end

  describe "GET /support" do
    let(:guidance) { "Email details show cleaned content without scripts or remote images." }
    let(:history_guidance) { "Select an email subject in the event history to read it." }

    def overview
      get support_path
      expect(response).to have_http_status(:ok)
      Nokogiri::HTML5(response.body).at_css("#overview").text.squish
    end

    context "as staff without the admin role" do
      it "explains how to open an email and what cleaned content it shows" do
        sign_in_staff
        expect(overview).to include(guidance, history_guidance)
      end
    end

    context "as a non-staff member" do
      it "omits the staff guidance" do
        sign_in_as(users(:regular_user))
        expect(overview).not_to include(guidance, history_guidance)
      end
    end
  end
end
