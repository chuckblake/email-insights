# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin journey events", type: :request do
  fixtures :accounts, :users

  let(:inbound_domain) { "inbox.example" }
  let(:tracking_address) { "maple-lantern@#{inbound_domain}" }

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

  def create_email(profile, subject: "Private subject", body: "Private text", clean_html: nil)
    profile.events.create!(kind: :email, subject:, body:, clean_html:, delivery_digest: SecureRandom.hex(32),
      occurred_at: Time.iso8601("2026-12-20T08:09:10.456-05:00"))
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

  describe "write requests to /admin/journey_profiles/:journey_profile_id/events/:id" do
    it "does not route mutations" do
      path = admin_journey_profile_event_path(1, 2)
      expect(path).to eq("/admin/journey_profiles/1/events/2")
      %i[post put patch delete].each do |method|
        expect { Rails.application.routes.recognize_path(path, method:) }.to raise_error(ActionController::RoutingError)
      end
    end
  end

  describe "GET /support" do
    let(:guidance) { "Email details show cleaned content without scripts or remote images." }

    def overview
      get support_path
      expect(response).to have_http_status(:ok)
      Nokogiri::HTML5(response.body).at_css("#overview").text.squish
    end

    context "as staff without the admin role" do
      it "explains the cleaned email content" do
        sign_in_staff
        expect(overview).to include(guidance)
      end
    end

    context "as a non-staff member" do
      it "omits the staff guidance" do
        sign_in_as(users(:regular_user))
        expect(overview).not_to include(guidance)
      end
    end
  end
end
