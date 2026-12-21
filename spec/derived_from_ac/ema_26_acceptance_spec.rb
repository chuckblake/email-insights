require "rails_helper"

# Independent acceptance coverage from EMA-26 and the accepted public interfaces.
# AC1: full escaped stored text, subject, UTC receipt time, and mail without HTML.
# AC2: locally ingested formatting, sandbox/CSP, and containment in the admin page.
# AC3: a tracking address repeated in the subject and message stays scrubbed.
# AC4: direct-request authorization, missing records, ownership, and email kind.
# Additional contract examples cover blank HTML, cache protection, Support, and repeat reads.
# Ambiguities: none. AuthenticationHelpers supplies sign_in_as; no journey inbound
# support harness or journey fixtures exist in the supplied support/fixture inventory.
# Account/user fixtures and the declared synthetic record/ingestion interfaces are used.
RSpec.describe "EMA-26 received journey email acceptance", type: :request, acceptance_ambiguity: "none" do
  fixtures :accounts, :users

  let(:staff_user) { users(:regular_user) }
  let(:inbound_domain) { "inbox.example" }
  let(:tracking_address) { "maple-lantern@#{inbound_domain}" }
  let(:report) { create_report }
  let(:profile) { create_profile(report) }
  let(:email) { store_email(profile) }
  let(:support_guidance) { "Email details show cleaned content without scripts or remote images." }

  around do |example|
    previous_domain = ENV["JOURNEY_INBOUND_DOMAIN"]
    ENV["JOURNEY_INBOUND_DOMAIN"] = inbound_domain
    example.run
  ensure
    if previous_domain.nil?
      ENV.delete("JOURNEY_INBOUND_DOMAIN")
    else
      ENV["JOURNEY_INBOUND_DOMAIN"] = previous_domain
    end
  end

  describe "GET /admin/journey_profiles/:journey_profile_id/events/:id" do
    context "as a guest" do
      it "refuses access without mail data", source_criterion: "EMA-26 AC4" do
        get admin_journey_profile_event_path(profile, email)

        expect_mail_refusal(email)
      end
    end

    context "as a non-staff member" do
      [ :user, :admin ].each do |role|
        it "refuses the #{role} role without mail data", source_criterion: "EMA-26 AC4" do
          member = users(:regular_user)
          member.update!(role: role, staff: false)
          sign_in_as(member)

          get admin_journey_profile_event_path(profile, email)

          expect_mail_refusal(email)
        end
      end
    end

    context "as staff without the admin role" do
      before do
        staff_user.update!(role: :user, staff: true)
        sign_in_as(staff_user)
      end

      [ :default_account, :other_account ].product([ :collecting, :withdrawn ]).each do |account_fixture, status|
        it "reads mail from #{account_fixture} on a #{status} report", source_criterion: "EMA-26 AC1" do
          target_report = create_report(account: accounts(account_fixture), status: status)
          target_profile = create_profile(target_report)
          target_email = store_email(target_profile)

          get admin_journey_profile_event_path(target_profile, target_email)

          expect(response).to have_http_status(:ok)
          document = page_document
          expect(document.at_css("h1")&.text&.strip).to eq(target_email.subject)
          expect(document.at_css("#journey-event-body")&.text).to eq(target_email.body)
        end
      end

      it "shows the full escaped subject and long body without HTML and uses UTC seconds", source_criterion: "EMA-26 AC1" do
        body = "<strong>Literal offer</strong> & savings.\n" + ("Complete stored prose. " * 30) +
          "\n</iframe><script id=\"ema26-text-breakout\">bad()</script> FINAL TEXT"
        mail = store_email(profile, subject: "Offer <em>as text</em> & details", body: body, clean_html: nil)

        get admin_journey_profile_event_path(profile, mail)

        expect(response).to have_http_status(:ok)
        document = page_document
        expect(mail.body.length).to be > 260
        expect(document.at_css("h1")&.text&.strip).to eq(mail.subject)
        expect(document.css("h1 em")).to be_empty
        expect(document.at_css("#journey-event-body")&.text).to eq(body)
        expect(document.css("#journey-event-body > *, #ema26-text-breakout")).to be_empty
        expect(response.body).to include("&lt;strong&gt;Literal offer&lt;/strong&gt; &amp; savings.")
        receipt_time = document.at_css("time#journey-event-time")
        expect(receipt_time&.text&.strip).to eq("2026-12-20T13:09:10Z")
        expect(receipt_time&.attribute("datetime")&.value).to eq("2026-12-20T13:09:10Z")
        expect(document.css("iframe")).to be_empty
      end

      { null: nil, empty: "", whitespace: "  \n\t" }.each do |description, html|
        it "omits the frame for #{description} HTML and keeps the stored text", source_criterion: "EMA-26 AC1; observable contract" do
          mail = store_email(profile, clean_html: html)

          get admin_journey_profile_event_path(profile, mail)

          expect(response).to have_http_status(:ok)
          document = page_document
          expect(document.at_css("#journey-event-body")&.text).to eq(mail.body)
          expect(document.css("iframe")).to be_empty
        end
      end

      it "contains a locally ingested formatted message in an inert cleaned frame", source_criterion: "EMA-26 AC2" do
        mail = ingest_email(subject: "Formatted offer", html: <<~HTML)
          <h2 style="color:#123abc">Formatted heading</h2>
          <p><strong>Bold offer</strong> and ordinary prose.</p>
          <table><tbody><tr><td>Offer detail</td></tr></tbody></table>
          <script>window.ema26ScriptRan = true;</script>
          <img src="https://pixel.invalid/ema26.gif" width="1" height="1">
          <p>&quot;&gt;&lt;/iframe&gt;&lt;script id=&quot;ema26-encoded-breakout&quot;&gt;window.ema26EncodedBreakout = true;&lt;/script&gt;</p>
        HTML

        get admin_journey_profile_event_path(profile, mail)

        expect(response).to have_http_status(:ok)
        admin_document = page_document
        expect(admin_document.at_css("#journey-event-body")&.text).to eq(mail.body)
        source = cleaned_frame_source(admin_document)
        cleaned_document = Nokogiri::HTML5.parse(source)
        policy = cleaned_document.at_css('meta[http-equiv="Content-Security-Policy"]')
        expect(policy&.attribute("content")&.value).to eq("default-src 'none'; style-src 'unsafe-inline'")
        policy_markup = %(<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">)
        expect(source).to match(/#{Regexp.escape(policy_markup)}.*<h2/m)

        heading = cleaned_document.at_css("h2")
        # AC2 requires preserved formatting and wording, not exact edge whitespace.
        expect(heading&.text&.strip).to eq("Formatted heading")
        expect(heading&.attribute("style")&.value).to match(/color:\s*#123abc/i)
        expect(cleaned_document.css("strong, b").map { |node| node.text.strip }).to include("Bold offer")
        expect(cleaned_document.css("table td").map { |node| node.text.strip }).to include("Offer detail")
        expect(cleaned_document.css("script, img, iframe, object, embed")).to be_empty
        expect(cleaned_document.css("[src], [href], [srcset]")).to be_empty
        expect(cleaned_document.xpath("//@*").map(&:name).grep(/\Aon/i)).to be_empty
        expect(source).not_to include("pixel.invalid", "ema26ScriptRan")

        expect(admin_document.css("h2").map { |node| node.text.strip }).not_to include("Formatted heading")
        expect(admin_document.css("#ema26-encoded-breakout")).to be_empty
        expect(admin_document.css("script").map(&:text).join).not_to include("ema26ScriptRan", "ema26EncodedBreakout")
        expect(response.body).to include("&lt;h2")
      end

      it "keeps quote and closing-frame markup inside the srcdoc attribute", source_criterion: "EMA-26 AC2 containment" do
        html = %("><script id="ema26-breakout">window.ema26Breakout = true;</script></iframe><p id="ema26-outside">Boundary text</p>)
        mail = store_email(profile, clean_html: html)

        get admin_journey_profile_event_path(profile, mail)

        expect(response).to have_http_status(:ok)
        admin_document = page_document
        source = cleaned_frame_source(admin_document)
        expect(source).to include(html)
        expect(admin_document.css("#ema26-breakout, #ema26-outside")).to be_empty
        expect(admin_document.css("script").map(&:text).join).not_to include("ema26Breakout")
      end

      it "shows scrubbed ingested subject and text without the repeated tracking address", source_criterion: "EMA-26 AC3" do
        mail = ingest_email(
          subject: "Private offer for #{tracking_address}",
          html: "<p>15% off for #{tracking_address}. Free shipping at $75.</p>"
        )

        get admin_journey_profile_event_path(profile, mail)

        expect(response).to have_http_status(:ok)
        admin_document = page_document
        subject = admin_document.at_css("h1")&.text&.strip
        body = admin_document.at_css("#journey-event-body")&.text
        expect(subject).to eq(mail.subject)
        expect(subject).to include("[redacted]")
        expect(body).to eq(mail.body)
        expect(body).to include("[redacted]", "15% off", "Free shipping at $75")
        source = cleaned_frame_source(admin_document)
        cleaned_text = Nokogiri::HTML5.parse(source).text
        expect(cleaned_text).to include("[redacted]", "15% off", "Free shipping at $75")
        [ response.body, source, cleaned_text ].each do |output|
          expect(output.downcase).not_to include(
            tracking_address, "maple-lantern", inbound_domain, profile.address_digest, mail.delivery_digest
          )
        end
      end

      it "protects the mail page from HTTP and Turbo caching", source_criterion: "EMA-26 cache constraints" do
        get admin_journey_profile_event_path(profile, email)

        expect(response).to have_http_status(:ok)
        expect(response.headers["Cache-Control"]).to eq("private, no-store")
        expect(page_document.css('head meta[name="turbo-cache-control"][content="no-cache"]').length).to eq(1)
      end

      it "returns 404 for a missing profile", source_criterion: "EMA-26 AC4" do
        mail = email
        missing_profile_id = JourneyProfile.maximum(:id).to_i + 1

        get admin_journey_profile_event_path(missing_profile_id, mail)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(mail.subject, mail.body)
      end

      it "returns 404 for a missing event", source_criterion: "EMA-26 AC4" do
        mail = email
        missing_event_id = JourneyEvent.maximum(:id).to_i + 1

        get admin_journey_profile_event_path(profile, missing_event_id)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(mail.subject, mail.body)
      end

      it "returns 404 for another profile's email even within the same report", source_criterion: "EMA-26 AC4" do
        other_profile = create_profile(report, label: "Other subscriber", address: "another@#{inbound_domain}")
        other_email = store_email(other_profile, subject: "Other profile private subject", body: "Other profile private body")

        get admin_journey_profile_event_path(profile, other_email)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(other_email.subject, other_email.body)
      end

      it "returns 404 for a non-email event on the requested profile", source_criterion: "EMA-26 AC4" do
        observation = profile.events.create!(
          kind: :cart, subject: "Private cart observation", body: "Private cart evidence", occurred_at: Time.current
        )

        get admin_journey_profile_event_path(profile, observation)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(observation.subject, observation.body)
      end

      it "only repeats reads when the mail page is requested twice", source_criterion: "EMA-26 read-only constraints" do
        mail = email

        expect {
          2.times do
            get admin_journey_profile_event_path(profile, mail)
            expect(response).to have_http_status(:ok)
          end
        }.not_to change {
          [ report.reload.attributes, profile.reload.attributes, mail.reload.attributes, profile.events.order(:id).pluck(:id) ]
        }
      end
    end
  end

  describe "GET /support" do
    context "as staff" do
      it "shows the exact cleaned-content guidance in the overview", source_criterion: "EMA-26 Support observable contract" do
        staff_user.update!(role: :user, staff: true)
        sign_in_as(staff_user)

        get "/support"

        expect(response).to have_http_status(:ok)
        expect(page_document.at_css("#overview")&.text&.squish).to include(support_guidance)
      end
    end

    context "as a non-staff member" do
      it "does not show the staff guidance", source_criterion: "EMA-26 Support observable contract" do
        member = users(:regular_user)
        member.update!(role: :user, staff: false)
        sign_in_as(member)

        get "/support"

        expect(response).to have_http_status(:ok)
        expect(page_document.at_css("#overview")&.text&.squish).not_to include(support_guidance)
      end
    end
  end

  def create_report(account: accounts(:default_account), status: :collecting)
    @report_sequence = (@report_sequence || 0) + 1
    account.journey_reports.create!(
      brand: "Acceptance shop #{@report_sequence}",
      slug: "ema26-#{SecureRandom.hex(8)}",
      week_of: Date.new(2096, 1, 1).beginning_of_week + (7 * @report_sequence),
      status: status
    )
  end

  def create_profile(target_report, label: "Subscriber", address: tracking_address)
    target_report.profiles.create!(label: label, address_digest: JourneyProfile.digest(address))
  end

  def store_email(target_profile, **attributes)
    target_profile.events.create!({
      kind: :email,
      subject: "EMA26 private email subject",
      body: "EMA26 private email body",
      clean_html: nil,
      occurred_at: Time.iso8601("2026-12-20T08:09:10-05:00"),
      delivery_digest: SecureRandom.hex(32)
    }.merge(attributes))
  end

  def ingest_email(subject:, html:)
    target_profile = profile
    expect(Journeys::Inbound.call(
      "OriginalRecipient" => tracking_address,
      "MessageID" => "ema26-#{SecureRandom.uuid}",
      "Subject" => subject,
      "HtmlBody" => html
    )).to eq(:ok)
    target_profile.events.email.order(:id).last.tap do |mail|
      expect(mail).to be_present
    end
  end

  def page_document
    Nokogiri::HTML5.parse(response.body)
  end

  # Read srcdoc through the outer HTML parser once, then parse that decoded value
  # separately. Do not unescape it again or inspect application source as an oracle.
  def cleaned_frame_source(admin_document)
    frames = admin_document.css("iframe")
    expect(frames.length).to eq(1)
    frame = frames.first
    expect(frame&.attribute("title")&.value).to eq("Cleaned email")
    expect(frame&.attribute("sandbox")&.value).to eq("")
    expect(frame&.attribute("src")).to be_nil
    source = frame&.attribute("srcdoc")&.value
    expect(source).to be_present
    source.to_s
  end

  def expect_mail_refusal(mail)
    expect(response).to have_http_status(:found)
    expect(response).to redirect_to("/")
    expect(flash[:alert]).to eq("Not authorized.")
    expect(response.body).not_to include(mail.subject, mail.body, profile.address_digest, mail.delivery_digest)
  end
end
