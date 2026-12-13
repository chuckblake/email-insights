# frozen_string_literal: true

require "rails_helper"
require "ferrum"

RSpec.describe "Journey publication", type: :request do
  include ActiveJob::TestHelper
  fixtures :accounts, :users

  let(:staff) { users(:admin_user) }
  let(:headers) { { "Authorization" => "Bearer #{staff.generate_api_key!}" } }
  let(:hook) { { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("postmark", "hook-secret") } }
  let(:address) { "ei-#{'a' * 32}@inbox.example" }
  let(:report) do
    staff.account.journey_reports.create!(brand: "Cliffs", slug: "cliffs", week_of: JourneyReport.current_week)
  end
  let(:profile) { report.profiles.create!(label: "Subscriber", address_digest: JourneyProfile.digest(address)) }
  let(:payload) do
    {
      "OriginalRecipient" => address, "MessageID" => "one", "Subject" => "Hello #{address}",
      "HtmlBody" => %(<h2 style="color:#abcd12;background:url(https://pixel.invalid)">Welcome</h2>
        <p>Sent to #{address.sub("@", "%2540")}</p><img src="https://pixel.invalid/id"><script>private()</script>
        <a href="https://unsub.invalid/#{address}">Save 15%</a>),
      "Headers" => [{ "Name" => "To", "Value" => address }], "Attachments" => [{ "Content" => "raw bytes" }]
    }
  end

  around do |example|
    old = ENV.to_h.slice("JOURNEY_INBOUND_DOMAIN", "POSTMARK_INBOUND_SECRET", "JOURNEYS_PAID_ONLY")
    ENV.update("JOURNEY_INBOUND_DOMAIN" => "inbox.example", "POSTMARK_INBOUND_SECRET" => "hook-secret", "JOURNEYS_PAID_ONLY" => "false")
    travel_to(Time.find_zone!(JourneyReport::ZONE).local(2026, 12, 14, 9, 15))
    example.run
  ensure
    travel_back
    %w[JOURNEY_INBOUND_DOMAIN POSTMARK_INBOUND_SECRET JOURNEYS_PAID_ONLY].each { |key| ENV[key] = old[key] }
  end

  def receive_email
    profile
    post "/webhooks/postmark", params: payload, headers: hook, as: :json
    expect(response).to have_http_status(:ok)
    profile.events.email.sole
  end

  def transition(operation)
    post "/api/v1/journeys/#{report.id}/transition", params: { operation: operation }, headers: headers, as: :json
  end

  # Returns what Rails logs at INFO while the block runs. The logger is always
  # detached, and an empty log fails the example.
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
    expect(output.string).not_to be_empty
    output.string
  end

  # The default draw: two different list words joined by one hyphen at the domain.
  def expect_readable_address(value, domain: "inbox.example")
    expect(value).to match(/\A[a-z]+-[a-z]+@#{Regexp.escape(domain)}\z/)
    first, second = value.delete_suffix("@#{domain}").split("-")
    expect(Journeys::AddressWords::WORDS).to include(first, second)
    expect(first).not_to eq(second)
  end

  # Checks the success envelope and returns the provisioned result.
  def provisioned_result(label)
    expect(response).to have_http_status(:ok)
    expect(response.headers["Cache-Control"]).to eq("private, no-store")
    expect(response.parsed_body).to match("ok" => true,
      "result" => { "id" => a_kind_of(Integer), "label" => label, "address" => a_kind_of(String) })
    response.parsed_body.fetch("result")
  end

  def draft_with(email)
    response_json = {
      title: "A first offer", intro: "A closer look at the welcome sequence.",
      findings: [{ heading: "First discount", text: "The welcome offer was 15%.", sources: [email.id] }]
    }
    client = instance_double(Ai::Clients::RubyLLM, ask: response_json.to_json)
    expect(Ai::Client).to receive(:from_prompt) do |prompt|
      expect(prompt.content).to include("Save 15%")
      expect(prompt.content).not_to include(address, "unsub.invalid")
      client
    end
    perform_enqueued_jobs(only: JourneyEditionJob) { transition("generate") }
    expect(report.reload).to be_draft
  end

  describe "GET /" do
    let(:reader) { users(:regular_user) }

    it "shows guests the cover and beta form, and takes a signed-in member to the latest published report" do
      email = receive_email
      email.create_frame!(thumbnail: "small", screenshot: "large")
      draft_with(email)
      transition("approve")
      JourneyPublicationJob.perform_now

      get root_path
      expect(response.body).to include("A first offer", "Fictional sample")
      expect(response.body).not_to include("First discount", address, image_report_path(report.slug, email.id, "thumb"))
      assert_select "#early-access form[action=?]", beta_signups_path
      assert_select "a[href=?]", new_registration_path, count: 0

      post session_path, params: { email_address: reader.email_address, password: "password" }
      expect(response).to redirect_to(root_path)
      [root_path, reports_path].each do |path|
        get path
        assert_select "#early-access", count: 0
        assert_select "main a[href=?]", report_path(report.slug), text: "Read the latest report"
      end
      get report_path(report.slug)
      expect(response.body).to include("First discount", image_report_path(report.slug, email.id, "thumb"))
    end
  end

  describe "GET /reports/summit-supply" do
    it "keeps the evidence out of the anonymous HTML and returns a signed-in member to the report" do
      get root_path
      expect(response.body).to include("Fictional sample", "Summit Supply")
      get report_path("summit-supply")
      assert_select ".gate a[href=?]", "/#early-access", text: "Get early access"
      assert_select "a[href=?]", new_registration_path, count: 0
      expect(response.body).not_to include("One cart, two reminders")
      post session_path, params: { email_address: users(:regular_user).email_address, password: "password" }
      expect(response).to redirect_to(report_path("summit-supply"))
      follow_redirect!
      expect(response.body).to include("One cart, two reminders", "Cart abandoner", "View email")
      expect(response.headers["Cache-Control"]).to include("no-store")
    end
  end

  describe "POST /webhooks/postmark" do
    let(:marked_mail) do
      {
        "From" => "private-sender@example.test", "To" => "private-to@example.test",
        "OriginalRecipient" => address, "Subject" => "private-subject-marker",
        "MessageID" => "private-message-id", "TextBody" => "private-text-marker",
        "HtmlBody" => "<p>private-html-marker</p>",
        "Attachments" => [{ "Content" => "private-attachment-marker" }]
      }
    end

    def expect_filtered_delivery(headers: {})
      profile
      log = capture_log { post "/webhooks/postmark", params: marked_mail, headers: headers, as: :json }
      expect(log).to include("POST", "/webhooks/postmark", "Parameters:", "[FILTERED]")
      markers = marked_mail.except("HtmlBody", "Attachments").values +
        ["private-html-marker", marked_mail.dig("Attachments", 0, "Content"), "hook-secret", hook.fetch("Authorization").split.last]
      markers.each { |marker| expect(log).not_to include(marker) }
    end

    it "filters the request log when accepting a delivery" do
      expect_filtered_delivery(headers: hook)
      expect(response).to have_http_status(:ok)
      expect(profile.events.sole).to be_email
    end

    it "filters the request log even when rejecting a delivery" do
      expect_filtered_delivery
      expect(response).to have_http_status(:unauthorized)
      expect(profile.events).to be_empty
    end

    it "rejects unauthenticated mail without saving it" do
      profile
      post "/webhooks/postmark", params: payload, as: :json
      expect(response).to have_http_status(:unauthorized)
      expect(profile.events).to be_empty
    end

    it "keeps sanitized evidence once per delivery and enqueues each screenshot once" do
      expect do
        2.times { receive_email }
      end.to have_enqueued_job(JourneyScreenshotJob).once
      event = profile.events.sole
      expect(event.clean_html).to include("Save 15%", "color:#abcd12")
      expect(event.attributes.to_json).not_to match(/#{'a' * 32}|pixel|unsub|private\(|raw bytes|inbox\.example/)
      post "/webhooks/postmark", params: payload.merge("MessageID" => "two"), headers: hook, as: :json
      expect(profile.events.count).to eq(2)
    end

    it "does not trust ToFull over the original envelope and ignores unknown recipients" do
      profile
      post "/webhooks/postmark", params: payload.merge("OriginalRecipient" => "unknown@example.com",
        "ToFull" => [{ "Email" => address }]), headers: hook, as: :json
      expect(response).to have_http_status(:ok)
      expect(profile.events).to be_empty
    end
  end

  describe "staff API" do
    it "requires a staff bearer key and scopes operations to the key's account" do
      get "/api/v1/journeys"
      expect(response).to have_http_status(:unauthorized)
      get "/api/v1/journeys", headers: { "Authorization" => "Bearer #{users(:regular_user).generate_api_key!}" }
      expect(response).to have_http_status(:forbidden)
      report.update!(account: users(:other_account_user).account)
      get "/api/v1/journeys/#{report.id}", headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it "provisions a one-time address and records a scrubbed page observation" do
      ENV["JOURNEY_INBOUND_DOMAIN"] = "  INBOX.EXAMPLE  "
      post "/api/v1/journeys", params: { brand: "Summit", week_of: "2026-12-21" }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      path = "/api/v1/journeys/#{response.parsed_body.dig('result', 'id')}"
      post "#{path}/profile", params: { label: "Cart" }, headers: headers, as: :json
      data = provisioned_result("Cart")
      expect_readable_address(data["address"])
      expect(JourneyProfile.find(data["id"]).address_digest).to eq(JourneyProfile.digest(data["address"]))
      post "#{path}/event", params: { profile_id: data["id"], kind: "website", subject: "Free shipping",
        occurred_at: Time.current.iso8601, body: "At $75, for #{data['address']}" }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      get path, headers: headers
      expect(response.body).to include("At $75")
      expect(response.body).not_to include(data["address"], "address_digest")
    end

    it "refuses to release unreviewed content or an edition without all screenshots" do
      email = receive_email
      draft_with(email)
      transition("publish")
      expect(response).to have_http_status(:conflict)
      transition("approve")
      expect(response).to have_http_status(:conflict)
      get report_path(report.slug)
      expect(response).to have_http_status(:not_found)
    end

    it "rejects out-of-snapshot citations and disclosures in draft edits" do
      draft_with(receive_email)
      [report.edition.merge("title" => address),
        report.edition.merge("findings" => [{ heading: "Invalid", text: "Unknown", sources: [-1] }])].each do |edition|
        patch "/api/v1/journeys/#{report.id}", params: { edition: edition }, headers: headers, as: :json
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    it "reserves one issue per Monday and queues the Sunday draft once" do
      receive_email
      post "/api/v1/journeys", params: { brand: "Other", week_of: report.week_of.iso8601 }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      release = report.release_at
      travel_to(release - 25.hours)
      expect { JourneyPublicationJob.perform_now }.not_to have_enqueued_job(JourneyEditionJob)
      travel_to(release - 24.hours)
      expect { 2.times { JourneyPublicationJob.perform_now } }.to have_enqueued_job(JourneyEditionJob).once
      expect(report.reload).to be_generating
    end

    it "keeps the approved edition private until the release time in New York" do
      email = receive_email
      email.create_frame!(thumbnail: "small", screenshot: "large")
      draft_with(email)
      transition("approve")
      release = report.release_at
      travel_to(release - 1.minute)
      JourneyPublicationJob.perform_now
      expect(report.reload).to be_approved
      travel_to(release)
      JourneyPublicationJob.perform_now
      expect(report.reload).to be_published
    end

    it "does not approve an outdated draft when more mail arrives before approval" do
      email = receive_email
      email.create_frame!(thumbnail: "small", screenshot: "large")
      draft_with(email)
      post "/webhooks/postmark", params: payload.merge("MessageID" => "changed"), headers: hook, as: :json
      transition("approve")
      expect(response).to have_http_status(:conflict)
      expect(report.reload).to be_draft
    end

    it "describes the publishing controls to an agent without disclosing credentials" do
      get "/api/v1/openapi"
      expect(response.parsed_body.dig("paths", "/api/v1/journeys/{id}/transition", "post",
        "requestBody", "content", "application/json", "schema", "properties", "operation", "enum")).to include("generate", "approve", "withdraw")
    end

    it "publishes the approved snapshot, guards both image sizes and permits withdrawal" do
      email = receive_email
      email.create_frame!(thumbnail: "small", screenshot: "large")
      draft_with(email)
      transition("approve")
      expect(report.reload).to be_approved
      2.times { JourneyPublicationJob.perform_now }
      expect(report.reload).to be_published
      get report_path(report.slug)
      expect(response.body).not_to include("First discount")
      get image_report_path(report.slug, email.id, "thumb")
      expect(response).to have_http_status(:unauthorized)
      sign_in_as(users(:other_account_user))
      get report_path(report.slug)
      expect(response.body).to include("First discount")
      get image_report_path(report.slug, email.id, "thumb")
      expect(response.body).to eq("small")
      get image_report_path(report.slug, email.id, "full")
      expect(response.body).to eq("large")
      expect(response.headers["Cache-Control"]).to include("no-store")
      post "/webhooks/postmark", params: payload.merge("MessageID" => "late"), headers: hook, as: :json
      late = profile.events.order(:id).last
      get image_report_path(report.slug, late.id, "full")
      expect(response).to have_http_status(:not_found)
      ENV["JOURNEYS_PAID_ONLY"] = "true"
      get image_report_path(report.slug, email.id, "full")
      expect(response).to have_http_status(:unauthorized)
      transition("withdraw")
      get report_path(report.slug)
      expect(response).to have_http_status(:not_found)
    end
  end

  # Collisions are forced only through JourneyProfile.draw_address, the one
  # candidate seam; the reservation and retry code runs unchanged.
  describe "tracking address allocation" do
    let(:held) { "maple-lantern@inbox.example" }

    def provision(label)
      post "/api/v1/journeys/#{report.id}/profile", params: { label: label }, headers: headers, as: :json
    end

    def deliver(recipient, message_id)
      post "/webhooks/postmark", params: { "OriginalRecipient" => recipient, "MessageID" => message_id,
        "Subject" => "A welcome offer", "TextBody" => "Free shipping at $75." }, headers: hook, as: :json
      expect(response).to have_http_status(:ok)
    end

    it "redraws a pair that a manual reservation holds" do
      reservation = JourneyAddressReservation.create!(address_digest: JourneyProfile.digest(held))
      draws = 0
      allow(JourneyProfile).to receive(:draw_address).and_wrap_original do |original, domain|
        (draws += 1) == 1 ? held : original.call(domain)
      end
      report
      headers

      expect { provision("Signup") }
        .to change(JourneyProfile, :count).by(1).and change(JourneyAddressReservation, :count).by(1)
      issued = provisioned_result("Signup")
      expect_readable_address(issued.fetch("address"))
      expect(issued.fetch("address")).not_to eq(held)
      expect(draws).to be >= 2
      expect(reservation.reload.address_digest).to eq(JourneyProfile.digest(held))
      digest = report.profiles.find(issued.fetch("id")).address_digest
      expect(digest).to eq(JourneyProfile.digest(issued.fetch("address")))
      expect(JourneyAddressReservation.where(address_digest: digest).count).to eq(1)
    end

    it "answers 409 after 100 reserved draws without adding a profile or reservation" do
      JourneyAddressReservation.create!(address_digest: JourneyProfile.digest(held))
      allow(JourneyProfile).to receive(:draw_address).and_return(held)
      report
      headers

      expect { provision("Signup") }.not_to change { [JourneyProfile.count, JourneyAddressReservation.count] }
      expect(response).to have_http_status(:conflict)
      expect(response.parsed_body).to eq("ok" => false, "error" => "Could not allocate a tracking address. Try again.")
      expect(JourneyProfile).to have_received(:draw_address).with("inbox.example").exactly(100).times
    end

    it "routes each message to a new address once and still routes a legacy hexadecimal address" do
      profile
      provision("Signup")
      issued = provisioned_result("Signup")
      new_address = issued.fetch("address")
      expect_readable_address(new_address)
      signup = report.profiles.find(issued.fetch("id"))

      deliver(new_address, "first")
      deliver(new_address, "second")
      expect(signup.events.email.count).to eq(2)
      deliver(new_address, "first")
      expect(signup.events.email.count).to eq(2)
      deliver("  #{new_address.upcase}  ", "third")
      expect(signup.events.email.count).to eq(3)

      deliver(address, "first")
      expect(profile.events.email.count).to eq(1)
      expect(signup.events.email.count).to eq(3)
    end

    context "with committed reports and separate HTTP sessions" do
      self.use_transactional_tests = false

      it "gives two reports that first draw the same pair distinct addresses" do
        reports = []
        threads = []
        original_key = staff.reload.attributes.slice("api_key_digest", "api_key_prefix", "api_key_created_at")
        words = Journeys::AddressWords::WORDS.sample(4)
        shared = "#{words[0]}-#{words[1]}@inbox.example"
        alternatives = ["#{words[2]}-#{words[3]}@inbox.example", "#{words[3]}-#{words[2]}@inbox.example"]
        digests = [shared, *alternatives].map { |candidate| JourneyProfile.digest(candidate) }
        kept = JourneyAddressReservation.where(address_digest: digests).ids
        barrier = Concurrent::CyclicBarrier.new(2)
        attempts = Concurrent::Map.new
        begin
          2.times do |index|
            reports << staff.account.journey_reports.create!(brand: "Synthetic Outdoors",
              slug: "allocation-#{SecureRandom.hex(6)}", week_of: JourneyReport.current_week + (100 + index).weeks)
          end
          request_headers = headers
          sessions = Array.new(2) { open_session }
          before = [JourneyProfile.count, JourneyAddressReservation.count]
          allow(JourneyProfile).to receive(:draw_address) do |domain|
            raise "Unexpected inbound domain: #{domain}" unless domain == "inbox.example"

            index = Thread.current[:allocation_worker]
            attempt = attempts.compute(index) { |count| count.to_i + 1 }
            next alternatives.fetch(index) if attempt > 1
            raise "Workers did not both draw the shared pair" unless barrier.wait(10)

            shared
          end

          sessions.each_with_index do |session, index|
            threads << Thread.new do
              Thread.current.report_on_exception = false
              Thread.current[:allocation_worker] = index
              ActiveRecord::Base.connection_pool.with_connection do
                session.post "/api/v1/journeys/#{reports[index].id}/profile", params: { label: "Concurrent signup" },
                  headers: request_headers, as: :json
                [session.response.status, session.response.headers["Cache-Control"], session.response.parsed_body]
              end
            end
          end
          threads.each { |thread| raise "Concurrent provisioning timed out" unless thread.join(15) }
          results = threads.map(&:value)

          expect(results.map { |status, cache, _body| [status, cache] }).to eq([[200, "private, no-store"]] * 2)
          issued = results.map { |_status, _cache, body| body.fetch("result") }
          addresses = issued.map { |result| result.fetch("address") }
          expect(addresses.uniq.size).to eq(2)
          expect(addresses).to include(shared)
          expect([attempts[0], attempts[1]].sort).to eq([1, 2])
          expect([JourneyProfile.count, JourneyAddressReservation.count]).to eq(before.map { |count| count + 2 })
          issued.each_with_index do |result, index|
            expect_readable_address(result.fetch("address"))
            digest = reports[index].profiles.find(result.fetch("id")).address_digest
            expect(digest).to eq(JourneyProfile.digest(result.fetch("address")))
            expect(JourneyAddressReservation.where(address_digest: digest).count).to eq(1)
          end
        ensure
          threads.each do |thread|
            thread.kill if thread.alive?
            begin
              thread.join(5)
            rescue StandardError
              nil # The main join above already reported a worker failure.
            end
          end
          begin
            reports.reverse_each { |created| created.destroy! if created.persisted? }
            JourneyAddressReservation.where(address_digest: digests).where.not(id: kept).find_each(&:destroy!)
          ensure
            staff.update_columns(original_key)
          end
        end
      end
    end
  end

  describe "readable alias privacy" do
    let(:alias_address) { "maple-lantern@inbox.example" }
    let(:token) { "0123456789abcdef" * 2 }
    let(:offers) { "15% off; Free shipping at $75" }
    let(:markers) do
      [alias_address, "MAPLE-LANTERN", "maple%252Dlantern", "maple&#45;lantern", "ma<b>ple</b>-la<span>ntern</span>",
        "ma<b>ple</b>-la<span>ntern</span>@inbox.example", "maple%<b> 2D</b>lantern", "maple&<b> #45;</b>lantern",
        "ei-<b>#{token.first(8)}</b><span>#{token.last(24)}</span>"].join("; ")
    end
    # Digest-backed like a manual profile. Provisioning issues random pairs, so
    # create it before any unstubbed draw: a draw of its pair is then skipped.
    let(:readable) { report.profiles.create!(label: "Reader", address_digest: JourneyProfile.digest(alias_address)) }
    let(:alias_mail) do
      {
        "OriginalRecipient" => alias_address, "From" => "alias-sender@sender.example", "MessageID" => "alias-message",
        "Subject" => "#{markers}; #{offers}", "TextBody" => "#{markers}; #{offers}; TEXT_MARKER",
        "HtmlBody" => "<p>#{markers}; #{offers}; HTML_MARKER</p>",
        "Headers" => [{ "Name" => "To", "Value" => alias_address }], "Attachments" => [{ "Content" => "ATTACHMENT_MARKER" }]
      }
    end
    let(:mail_markers) do
      [alias_address, "alias-sender@sender.example", "alias-message", "TEXT_MARKER", "HTML_MARKER", "ATTACHMENT_MARKER"]
    end
    let(:rejection) { { "ok" => false, "error" => "Check the issue date, public labels, evidence and required fields." } }

    # The criterion's reading of an output, written without the Redactor: tags
    # and whitespace are removed before each percent/entity decode, until stable.
    def normalized(value)
      current = value.to_s
      10.times do
        candidate = CGI.unescapeHTML(URI::DEFAULT_PARSER.unescape(current.gsub(/<[^>]*>/m, "").gsub(/[[:space:]\p{Cf}]/, "")))
        return candidate.downcase if candidate == current

        current = candidate
      end
      raise "the output did not settle within ten rounds"
    end

    def strings_in(value)
      case value
      when Hash then value.values.flat_map { |entry| strings_in(entry) }
      when Array then value.flat_map { |entry| strings_in(entry) }
      when String then [value]
      else []
      end
    end

    def expect_private(value, markers: ["maple-lantern", token])
      [value.to_json, *strings_in(value)].each do |string|
        [string, Nokogiri::HTML5.fragment(string).text].each do |reading|
          markers.each { |marker| expect(normalized(reading)).not_to include(normalized(marker)) }
        end
      end
    end

    def expect_offers(value)
      expect(value).to include("15% off", "Free shipping at $75")
    end

    def expect_request_log(log, verb:, path:, status:, markers: [])
      expect(log).to match(/Started #{verb} "#{Regexp.escape(path)}"/)
      expect(log).to match(/Completed #{status}\b/)
      expect(log).to include("Parameters:", "[FILTERED]")
      markers.each { |marker| expect(log).not_to include(marker) }
      expect_private(log, markers: ["maple-lantern", token, *markers])
    end

    def receive_alias_mail
      readable
      post "/webhooks/postmark", params: alias_mail, headers: hook, as: :json
      expect(response).to have_http_status(:ok)
      readable.events.email.sole
    end

    def generate_draft(email)
      copy = {
        title: "An editorial review", intro: "The customer received an introductory offer.",
        findings: [{ heading: "The first offer", text: "The message offered a saving.", sources: [email.id] }]
      }
      client = instance_double(Ai::Clients::RubyLLM, ask: copy.to_json)
      expect(Ai::Client).to receive(:from_prompt) do |prompt|
        expect_private(prompt.content)
        client
      end
      perform_enqueued_jobs(only: JourneyEditionJob) { transition("generate") }
      expect(response).to have_http_status(:ok)
      expect(report.reload).to be_draft
    end

    def capture_with_ferrum(email)
      documents = []
      frame = instance_double(Ferrum::Frame)
      page = instance_double(Ferrum::Page, main_frame: frame, command: nil, resize: nil)
      browser = instance_double(Ferrum::Browser, create_page: page, quit: nil)
      allow(Ferrum::Browser).to receive(:new).and_return(browser)
      allow(frame).to receive(:content=) { |document| documents << document }
      allow(page).to receive(:evaluate).and_return(1_300)
      allow(page).to receive(:screenshot).and_return(Base64.strict_encode64("synthetic frame"))

      Journeys::Capture.call(email)

      expect(email.reload.frame).to be_present
      expect(documents.size).to eq(1)
      expect_private(documents.first)
      expect_offers(Nokogiri::HTML5.fragment(documents.first).text)
    end

    it "stores scrubbed evidence from an authenticated delivery and keeps the mail out of its log" do
      readable
      log = capture_log do
        expect { post "/webhooks/postmark", params: alias_mail, headers: hook, as: :json }.to change(readable.events, :count).by(1)
      end
      expect(response).to have_http_status(:ok)
      email = readable.events.email.sole
      expect_private([email.subject, email.body, email.clean_html])
      [email.subject, email.body, Nokogiri::HTML5.fragment(email.clean_html).text].each { |value| expect_offers(value) }
      expect_request_log(log, verb: "POST", path: "/webhooks/postmark", status: 200,
        markers: mail_markers + ["hook-secret", hook.fetch("Authorization").split.last])
      capture_with_ferrum(email)
    end

    it "rejects an unauthenticated delivery without writes and keeps the mail out of its log" do
      readable
      log = capture_log do
        expect { post "/webhooks/postmark", params: alias_mail, as: :json }.not_to change(JourneyEvent, :count)
      end
      expect(response).to have_http_status(:unauthorized)
      expect_request_log(log, verb: "POST", path: "/webhooks/postmark", status: 401, markers: mail_markers)
    end

    it "keeps the offers' spacing when a split encoding is redacted from stored evidence" do
      split = "maple%<b> 2D</b>lantern; #{offers}"
      readable
      post "/webhooks/postmark", params: alias_mail.merge("Subject" => split, "HtmlBody" => "<p>#{split}</p>"), headers: hook, as: :json
      expect(response).to have_http_status(:ok)
      email = readable.events.email.sole
      expect(email.subject).to eq("[redacted]; #{offers}")
      expect(email.body).to eq("[redacted]; #{offers}")

      post "/api/v1/journeys/#{report.id}/event", params: { profile_id: readable.id, kind: "website", subject: split, body: split,
        occurred_at: Time.current.iso8601 }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      get "/api/v1/journeys/#{report.id}", headers: headers
      rows = response.parsed_body.dig("result", "events")
      expect(rows.size).to eq(2)
      expect(rows.map { |row| row["subject"] }).to all(eq("[redacted]; #{offers}"))
      expect(rows.map { |row| row["body"] }).to all(eq("[redacted]; #{offers}"))
    end

    it "keeps hex joined from a split encoding out of stored evidence and the screenshot" do
      tagged = "ei-#{token.first(8)}%<b>38</b>#{token.last(23)}; #{offers}"
      spaced = "ei-#{token.first(8)}%<b> 38</b>#{token.last(23)}; #{offers}"
      readable
      post "/webhooks/postmark", params: alias_mail.merge("Subject" => spaced, "HtmlBody" => "<p>#{tagged}</p>"), headers: hook, as: :json
      expect(response).to have_http_status(:ok)
      email = readable.events.email.sole
      expect_private([email.subject, email.body, email.clean_html])
      [email.subject, email.body, Nokogiri::HTML5.fragment(email.clean_html).text].each { |value| expect_offers(value) }
      capture_with_ferrum(email)

      post "/api/v1/journeys/#{report.id}/event", params: { profile_id: readable.id, kind: "website", subject: spaced, body: tagged,
        occurred_at: Time.current.iso8601 }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      get "/api/v1/journeys/#{report.id}", headers: headers
      expect_private(response.parsed_body)
      rows = response.parsed_body.dig("result", "events")
      expect(rows.size).to eq(2)
      rows.each { |row| [row["subject"], row["body"]].each { |value| expect_offers(value) } }
    end

    it "keeps quoted-tag aliases and hex that decoding spaces again out of stored evidence and the screenshot" do
      quoted = "ma<b title='>'>ple</b>-lantern; #{offers}"
      respaced = "ei-#{token.first(8)}% 25% 2038#{token.last(23)}; #{offers}"
      readable
      post "/webhooks/postmark", params: alias_mail.merge("Subject" => quoted, "HtmlBody" => "<p>#{respaced}</p>"), headers: hook, as: :json
      expect(response).to have_http_status(:ok)
      post "/webhooks/postmark", params: alias_mail.merge("MessageID" => "alias-text", "Subject" => respaced, "TextBody" => quoted,
        "HtmlBody" => ""), headers: hook, as: :json
      expect(response).to have_http_status(:ok)
      emails = readable.events.email.order(:id).to_a
      expect(emails.size).to eq(2)
      emails.each do |email|
        expect_private([email.subject, email.body, email.clean_html])
        [email.subject, email.body, Nokogiri::HTML5.fragment(email.clean_html).text].each { |value| expect_offers(value) }
        capture_with_ferrum(email)
      end

      post "/api/v1/journeys/#{report.id}/event", params: { profile_id: readable.id, kind: "website", subject: quoted, body: respaced,
        occurred_at: Time.current.iso8601 }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      get "/api/v1/journeys/#{report.id}", headers: headers
      expect_private(response.parsed_body)
      rows = response.parsed_body.dig("result", "events")
      expect(rows.size).to eq(3)
      rows.each { |row| [row["subject"], row["body"]].each { |value| expect_offers(value) } }
    end

    it "keeps respaced encodings and browser character references out of stored evidence and the screenshot" do
      respaced = "maple% 25% 202Dlantern; #{offers}"
      named = "maple-&NewLine;lantern; #{offers}"
      unterminated = "maple&#45lantern; #{offers}"
      readable
      post "/webhooks/postmark", params: alias_mail.merge("Subject" => respaced, "HtmlBody" => "<p>#{named}</p>"), headers: hook, as: :json
      expect(response).to have_http_status(:ok)
      post "/webhooks/postmark", params: alias_mail.merge("MessageID" => "alias-text", "Subject" => named, "TextBody" => unterminated,
        "HtmlBody" => ""), headers: hook, as: :json
      expect(response).to have_http_status(:ok)
      emails = readable.events.email.order(:id).to_a
      expect(emails.size).to eq(2)
      emails.each do |email|
        expect_private([email.subject, email.body, email.clean_html])
        [email.subject, email.body, Nokogiri::HTML5.fragment(email.clean_html).text].each { |value| expect_offers(value) }
        capture_with_ferrum(email)
      end

      post "/api/v1/journeys/#{report.id}/event", params: { profile_id: readable.id, kind: "website", subject: unterminated, body: respaced,
        occurred_at: Time.current.iso8601 }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      get "/api/v1/journeys/#{report.id}", headers: headers
      expect_private(response.parsed_body)
      rows = response.parsed_body.dig("result", "events")
      expect(rows.size).to eq(3)
      rows.each { |row| [row["subject"], row["body"]].each { |value| expect_offers(value) } }
    end

    it "keeps an alias that HTML table parsing joins out of stored evidence and the screenshot" do
      tabled = "<table><tr><td>-lantern</td></tr>maple</table>; #{offers}"
      readable
      post "/webhooks/postmark", params: alias_mail.merge("Subject" => tabled, "HtmlBody" => "<p>#{tabled}</p>"), headers: hook, as: :json
      expect(response).to have_http_status(:ok)
      post "/webhooks/postmark", params: alias_mail.merge("MessageID" => "alias-text", "Subject" => tabled, "TextBody" => tabled,
        "HtmlBody" => ""), headers: hook, as: :json
      expect(response).to have_http_status(:ok)
      emails = readable.events.email.order(:id).to_a
      expect(emails.size).to eq(2)
      emails.each do |email|
        expect_private([email.subject, email.body, email.clean_html])
        [email.subject, email.body, Nokogiri::HTML5.fragment(email.clean_html).text].each { |value| expect_offers(value) }
        capture_with_ferrum(email)
      end

      post "/api/v1/journeys/#{report.id}/event", params: { profile_id: readable.id, kind: "website", subject: tabled, body: tabled,
        occurred_at: Time.current.iso8601 }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      get "/api/v1/journeys/#{report.id}", headers: headers
      expect_private(response.parsed_body)
      rows = response.parsed_body.dig("result", "events")
      expect(rows.size).to eq(3)
      rows.each { |row| [row["subject"], row["body"]].each { |value| expect_offers(value) } }
    end

    it "keeps text that the parser moves in the rendered email out of stored evidence and the screenshot" do
      # The renderer writes a caption as a span, which the parser moves before its table.
      captioned = "<table><tbody><tr><td>-lantern</td></tr></tbody><caption>maple</caption></table>; #{offers}"
      hex = "<table><tbody><tr><td>#{token.last(24)}</td></tr></tbody><caption>ei-#{token.first(8)}</caption></table>; #{offers}"
      readable
      [[captioned, "alias-caption"], [hex, "alias-hex"]].each do |body, id|
        post "/webhooks/postmark", params: alias_mail.merge("MessageID" => id, "Subject" => body, "HtmlBody" => body),
          headers: hook, as: :json
        expect(response).to have_http_status(:ok)
      end
      emails = readable.events.email.order(:id).to_a
      expect(emails.size).to eq(2)
      emails.each do |email|
        expect_private([email.subject, email.body, email.clean_html])
        [email.subject, email.body, Nokogiri::HTML5.fragment(email.clean_html).text].each { |value| expect_offers(value) }
        capture_with_ferrum(email)
      end

      get "/api/v1/journeys/#{report.id}", headers: headers
      expect(response).to have_http_status(:ok)
      expect_private(response.parsed_body)
    end

    ["maple-lantern", "maple-lantern@inbox.example"].each do |marker|
      it "rejects the brand #{marker.inspect} without saving, echoing or logging it" do
        week = (report.week_of + 7.days).iso8601
        request_headers = headers
        log = capture_log do
          expect { post "/api/v1/journeys", params: { brand: marker, week_of: week }, headers: request_headers, as: :json }
            .not_to change(JourneyReport, :count)
        end
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body).to eq(rejection)
        expect_request_log(log, verb: "POST", path: "/api/v1/journeys", status: 422, markers: [marker])
      end

      it "rejects the label #{marker.inspect} without saving, echoing or logging it" do
        path = "/api/v1/journeys/#{report.id}/profile"
        request_headers = headers
        log = capture_log do
          expect { post path, params: { label: marker }, headers: request_headers, as: :json }
            .not_to change { [JourneyProfile.count, JourneyAddressReservation.count] }
        end
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body).to eq(rejection)
        expect_request_log(log, verb: "POST", path: path, status: 422, markers: [marker])
      end
    end

    it "returns the provisioned address once and keeps it out of logs and later responses" do
      readable
      path = "/api/v1/journeys/#{report.id}/profile"
      request_headers = headers
      log = capture_log { post path, params: { label: "New subscriber" }, headers: request_headers, as: :json }
      result = provisioned_result("New subscriber")
      provisioned = result.fetch("address")
      expect_readable_address(provisioned)
      local_part = provisioned.split("@").first
      expect(local_part).to be_present
      expect_request_log(log, verb: "POST", path: path, status: 200, markers: [provisioned, local_part])
      hidden = ["maple-lantern", token, provisioned, local_part]

      ["/api/v1/journeys", "/api/v1/journeys/#{report.id}"].each do |route|
        get route, headers: request_headers
        expect(response).to have_http_status(:ok)
        expect_private(response.parsed_body, markers: hidden)
      end

      post "/api/v1/journeys/#{report.id}/event", params: { profile_id: result.fetch("id"), kind: "cart",
        subject: "Added an item #{provisioned}", body: "Cart activity #{local_part}", occurred_at: Time.current.iso8601 },
        headers: request_headers, as: :json
      expect(response).to have_http_status(:ok)
      expect_private(response.parsed_body, markers: hidden)
      stored = JourneyEvent.find(response.parsed_body.dig("result", "id"))
      expect_private([stored.subject, stored.body], markers: hidden)

      generate_draft(receive_alias_mail)
      edition = report.reload.edition.except("event_ids").merge("title" => "A reviewed customer journey")
      patch "/api/v1/journeys/#{report.id}", params: { edition: edition }, headers: request_headers, as: :json
      expect(response).to have_http_status(:ok)
      expect_private(response.parsed_body, markers: hidden)

      transition("withdraw")
      expect(response).to have_http_status(:ok)
      expect_private(response.parsed_body, markers: hidden)
    end

    context "with a generated draft" do
      before { generate_draft(receive_alias_mail) }

      %w[title intro heading text].product(["maple-lantern", "maple-lantern@inbox.example"]).each do |field, marker|
        it "rejects #{field} copy holding #{marker.inspect} and keeps the prior edition" do
          prior = report.reload.edition.deep_dup
          edition = prior.except("event_ids").deep_dup
          edition.merge!("title" => "TITLE_MARKER", "intro" => "INTRO_MARKER")
          edition["findings"].first.merge!("heading" => "HEADING_MARKER", "text" => "FINDING_MARKER")
          copy = %w[title intro].include?(field) ? edition : edition["findings"].first
          copy[field] = "#{marker} FIELD_MARKER"
          path = "/api/v1/journeys/#{report.id}"
          request_headers = headers
          log = capture_log { patch path, params: { edition: edition }, headers: request_headers, as: :json }

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.parsed_body).to eq(rejection)
          expect(report.reload.edition).to eq(prior)
          expect_request_log(log, verb: "PATCH", path: path, status: 422,
            markers: [marker, "TITLE_MARKER", "INTRO_MARKER", "HEADING_MARKER", "FINDING_MARKER", "FIELD_MARKER"])
        end
      end

      it "accepts a safe edit and returns an alias-free show result" do
        edition = report.reload.edition.except("event_ids").merge("title" => "A reviewed customer journey")
        patch "/api/v1/journeys/#{report.id}", params: { edition: edition }, headers: headers, as: :json
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.dig("result", "edition", "title")).to eq("A reviewed customer journey")
        expect(report.reload.edition.fetch("title")).to eq("A reviewed customer journey")
        expect_private(response.parsed_body)
      end
    end

    it "keeps evidence private through observations, review, publication and the reader report" do
      email = receive_alias_mail
      capture_with_ferrum(email)
      other = report.profiles.create!(label: "Cart visitor", address_digest: JourneyProfile.digest("lantern-maple@inbox.example"))
      hidden = ["maple-lantern", "lantern-maple", token]
      observations = [
        ["Chronology later", "2026-12-14T08:30:00-05:00"],
        ["Chronology earlier", "2026-12-14T08:00:00-05:00"],
        ["Chronology same time", "2026-12-14T08:30:00-05:00"]
      ].map do |subject, occurred_at|
        post "/api/v1/journeys/#{report.id}/event", params: { profile_id: readable.id, kind: "cart",
          subject: "#{subject}: #{markers}", body: "#{markers}; #{offers}", occurred_at: occurred_at }, headers: headers, as: :json
        expect(response).to have_http_status(:ok)
        expect_private(response.parsed_body, markers: hidden)
        event = readable.events.find(response.parsed_body.dig("result", "id"))
        expect_private([event.subject, event.body], markers: hidden)
        expect_offers(event.body)
        event
      end
      older = staff.account.journey_reports.create!(brand: "Earlier issue", slug: "earlier-issue", week_of: report.week_of - 7.days)

      get "/api/v1/journeys", headers: headers
      expect(response).to have_http_status(:ok)
      expect_private(response.parsed_body, markers: hidden)
      index = response.parsed_body.fetch("result")
      weeks = index.map { |entry| entry.fetch("week_of") }
      expect(weeks).to eq(weeks.sort.reverse)
      expect(index.map { |entry| entry.fetch("id") }).to include(report.id, older.id)

      get "/api/v1/journeys/#{report.id}", headers: headers
      expect(response).to have_http_status(:ok)
      expect_private(response.parsed_body, markers: hidden)
      shown = response.parsed_body.fetch("result")
      expect(shown.fetch("profiles").map { |entry| entry.fetch("id") }).to eq([readable.id, other.id].sort)
      timeline = (observations + [email]).sort_by { |event| [event.occurred_at, event.id] }.map(&:id)
      expect(shown.fetch("events").map { |entry| entry.fetch("id") }).to eq(timeline)

      generate_draft(email)
      expect_private(report.reload.edition, markers: hidden)
      %w[approve publish].each do |operation|
        transition(operation)
        expect(response).to have_http_status(:ok)
        expect_private(response.parsed_body, markers: hidden)
      end
      expect(report.reload).to be_published

      sign_in_as(users(:regular_user))
      get report_path(report.slug)
      expect(response).to have_http_status(:ok)
      expect_private(response.body, markers: hidden)
      expect(response.body).to include("An editorial review")
      positions = ["Chronology earlier", "Chronology later", "Chronology same time"].map { |subject| response.body.index(subject) }
      expect(positions).to all(be_a(Integer))
      expect(positions).to eq(positions.sort)
    end
  end

  # A cut must not turn the permitted nonmatch maple-lantern-extra into a
  # bounded pair. The oracle is the bounded pattern and literal expected text,
  # not the substring check of expect_private, which rejects the nonmatch.
  describe "safe evidence cuts" do
    let(:bounded) { /(?<![A-Za-z0-9_-])maple-lantern(?![A-Za-z0-9_-])/i }

    def deliver_subject(subject, message_id: "cut-mail")
      profile
      post "/webhooks/postmark", params: {
        OriginalRecipient: address, MessageID: message_id, Subject: subject, TextBody: "A welcome offer."
      }, headers: hook, as: :json
      expect(response).to have_http_status(:ok)
      profile.events.email.order(:id).last
    end

    def record_body(body = nil)
      params = { profile_id: profile.id, kind: "cart", subject: "Added a backpack", occurred_at: Time.current.iso8601 }
      params[:body] = body unless body.nil?
      post "/api/v1/journeys/#{report.id}/event", params: params, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("ok" => true, "result" => include("id" => a_kind_of(Integer)))
      report.events.find(response.parsed_body.dig("result", "id"))
    end

    def publish(events)
      events.select(&:email?).each { |event| event.create_frame!(thumbnail: "small", screenshot: "large") }
      copy = {
        title: "A welcome offer", intro: "The observed sequence.",
        findings: [{ heading: "The evidence", text: "The sequence includes an offer.", sources: events.map(&:id) }]
      }
      allow(Ai::Client).to receive(:from_prompt).and_return(instance_double(Ai::Clients::RubyLLM, ask: copy.to_json))
      perform_enqueued_jobs(only: JourneyEditionJob) { transition("generate") }
      %w[approve publish].each do |operation|
        transition(operation)
        expect(response).to have_http_status(:ok)
      end
      expect(report.reload).to be_published
    end

    def published_entries(events)
      publish(events)
      sign_in_as(users(:regular_user))
      get report_path(report.slug)
      expect(response).to have_http_status(:ok)
      Nokogiri::HTML5.parse(response.body)
    end

    it "clips stored subjects and observation bodies at a safe word and reads them back" do
      subject_lead = "X " * 118
      body_lead = "X " * 2493
      email = deliver_subject("#{subject_lead}.maple-lantern-extra")
      observation = record_body("#{body_lead}.maple-lantern-extra")

      expect(email.subject).to eq(subject_lead.rstrip)
      expect(email.subject.length).to eq(235)
      expect(observation.body).to eq(body_lead.rstrip)
      expect(observation.body.length).to eq(4985)
      [email.subject, observation.body].each { |field| expect(field).not_to match(bounded) }

      get "/api/v1/journeys/#{report.id}", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.headers["Cache-Control"]).to eq("private, no-store")
      rows = response.parsed_body.dig("result", "events").index_by { |row| row.fetch("id") }
      expect(rows.keys).to eq([email.id, observation.id])
      [email, observation].each do |event|
        expect(rows.fetch(event.id)).to include("subject" => event.subject, "body" => event.body)
        expect(rows.fetch(event.id).values_at("subject", "body").join("\n")).not_to match(bounded)
      end

      document = published_entries([email, observation])
      entries = document.css("#event-#{email.id}, #event-#{observation.id}")
      expect(entries.map { |entry| entry["id"] }).to eq(["event-#{email.id}", "event-#{observation.id}"])
      expect(document.at_css("#event-#{email.id} h3").text).to eq(subject_lead.rstrip)
      entries.each do |entry|
        expect(entry.to_html).not_to match(bounded)
        expect(entry.text).not_to match(bounded)
      end
    end

    it "stores fitting nonmatches exactly and keeps the empty-field defaults" do
      text = "15% off; maple-lantern-extra; Free shipping at $75"
      expect(deliver_subject(text).subject).to eq(text)
      expect(record_body(text).body).to eq(text)
      expect(deliver_subject("   ", message_id: "blank-mail").subject).to eq("Untitled email")
      expect(record_body.body).to eq("")
    end

    it "keeps the first stored subject when a delivery is repeated" do
      first = deliver_subject("#{'X ' * 118}.maple-lantern-extra")
      expect { deliver_subject("A replacement subject") }.not_to change(profile.events, :count)
      expect(first.reload.subject).to eq(("X " * 118).rstrip)
    end
  end

  describe "report excerpts" do
    let(:bounded) { /(?<![A-Za-z0-9_-])maple-lantern(?![A-Za-z0-9_-])/i }

    # Publishes a report directly with one email per body, so no AI or
    # screenshot work runs, and returns the parsed report for a signed-in reader.
    def read_report(*bodies)
      events = bodies.each_with_index.map do |body, index|
        event = profile.events.create!(kind: :email, subject: "Offer #{index + 1}", body: body,
          occurred_at: Time.current + index.minutes, delivery_digest: Digest::SHA256.hexdigest("excerpt-#{index}"))
        event.create_frame!(thumbnail: "small", screenshot: "large")
        event
      end
      report.update!(status: :published, published_at: Time.current, edition: {
        "title" => "A welcome offer", "intro" => "The observed sequence.", "event_ids" => events.map(&:id),
        "findings" => [{ "heading" => "The evidence", "text" => "The messages show an offer.", "sources" => events.map(&:id) }]
      })
      sign_in_as(users(:regular_user))
      get report_path(report.slug)
      expect(response).to have_http_status(:ok)
      events.each_with_index { |event, index| expect(event.reload.body).to eq(bodies.fetch(index)) }
      [Nokogiri::HTML5.parse(response.body), events]
    end

    def excerpt(document, event)
      paragraph = document.at_css("#event-#{event.id} > div > p")
      expect(paragraph).to be_present
      expect(paragraph.text.length).to be <= 260
      paragraph
    end

    it "drops an unsafe final word before the omission text and keeps the full dialog text" do
      lead = ("X " * 120) + "OK "
      document, events = read_report("#{lead}.maple-lantern-extra")

      expect(excerpt(document, events.sole).text).to eq("#{lead.rstrip}...")
      expect(response.body).not_to match(bounded)
      expect(document.text).not_to match(bounded)
      expect(document.at_css("#event-#{events.sole.id} dialog details p").text).to eq("#{lead}.maple-lantern-extra")
    end

    it "renders fitting bodies exactly, including a nonmatch and the exact limit" do
      bodies = ["15% off; maple-lantern-extra; Free shipping at $75", ("X " * 129) + "OK"]
      document, events = read_report(*bodies)

      events.zip(bodies).each { |event, body| expect(excerpt(document, event).text).to eq(body) }
    end

    it "keeps the prose prefix, punctuation and spacing" do
      document, events = read_report("Free shipping. " * 20)

      expect(excerpt(document, events.sole).text).to eq("#{('Free shipping. ' * 17).rstrip}...")
    end

    it "shows stored markup as escaped literal text" do
      document, events = read_report("<b>Offer</b> & " + ("Free shipping. " * 20))
      paragraph = excerpt(document, events.sole)

      expect(paragraph.text).to eq("#{('<b>Offer</b> & ' + ('Free shipping. ' * 16)).rstrip}...")
      expect(paragraph.css("b")).to be_empty
      expect(paragraph.to_html).to include("&lt;b&gt;Offer&lt;/b&gt; &amp;")
    end

    it "omits the excerpt for blank bodies and shows only the omission text when no word fits" do
      document, events = read_report("", " \n\t ", "Z" * 261)

      events.first(2).each do |event|
        expect(document.at_css("#event-#{event.id}")).to be_present
        expect(document.at_css("#event-#{event.id} > div > p")).to be_nil
      end
      expect(excerpt(document, events.last).text).to eq("...")
    end

    it "explains early previews on the Support overview" do
      sign_in_as(users(:regular_user))
      get "/support"
      expect(response).to have_http_status(:ok)
      overview = Nokogiri::HTML5.parse(response.body).at_css("section#overview")
      expect(overview.text.squish).to include(
        "Long report previews may end early to keep tracking addresses private. The full stored email text remains in the email dialog."
      )
    end

    it "explains tracking addresses beside the API key instructions in the Support API section" do
      sign_in_as(staff)
      get "/support"
      expect(response).to have_http_status(:ok)
      api = Nokogiri::HTML5.parse(response.body).at_css("section#api")
      expect(api.text.squish).to include(
        "A journey tracking address is two different words joined by one hyphen, at the inbound domain.",
        "The address is shown once. Save it in restricted operator or agent storage.",
        "Use one profile and its address for one website signup and all of that signup's follow-up mail.",
        "A tracking address is routing information, never authentication.",
        "Authorization: Bearer", "/api/v1", "/.well-known/agent.json", "/api/v1/openapi", "/llms.txt", "/api/v1/me"
      )
      expect(api.css("a").map { |link| link["href"] }).to include(settings_api_key_path)
    end
  end
end
