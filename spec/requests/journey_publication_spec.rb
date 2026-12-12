# frozen_string_literal: true

require "rails_helper"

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
    it "shows the public cover and takes a new reader to the latest published report" do
      email = receive_email
      email.create_frame!(thumbnail: "small", screenshot: "large")
      draft_with(email)
      transition("approve")
      JourneyPublicationJob.perform_now

      get root_path
      expect(response.body).to include("A first offer", "Fictional sample")
      expect(response.body).not_to include("First discount", address, image_report_path(report.slug, email.id, "thumb"))
      post start_registration_path, params: { email_address: "latest@example.com" }
      follow_redirect!
      post registration_path, params: { registration_form: {
        first_name: "New", last_name: "Reader", email_address: "latest@example.com",
        password: "uncommon-test-password", password_confirmation: "uncommon-test-password"
      } }
      expect(response).to redirect_to(report_path(report.slug))
    end
  end

  describe "GET /reports/summit-supply" do
    it "keeps the evidence out of the anonymous HTML and returns a new reader to the report" do
      get root_path
      expect(response.body).to include("Fictional sample", "Summit Supply")
      get report_path("summit-supply")
      expect(response.body).to include("Create a free account")
      expect(response.body).not_to include("One cart, two reminders")
      post registration_path, params: { registration_form: {
        first_name: "New", last_name: "Reader", email_address: "reader@example.com",
        password: "uncommon-test-password", password_confirmation: "uncommon-test-password"
      } }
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
      output = StringIO.new
      logger = ActiveSupport::Logger.new(output)
      logger.level = Logger::INFO
      Rails.logger.broadcast_to(logger)
      begin
        post "/webhooks/postmark", params: marked_mail, headers: headers, as: :json
      ensure
        Rails.logger.stop_broadcasting_to(logger)
      end

      log = output.string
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
      post "/api/v1/journeys", params: { brand: "Summit", week_of: "2026-12-21" }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      path = "/api/v1/journeys/#{response.parsed_body.dig('result', 'id')}"
      post "#{path}/profile", params: { label: "Cart" }, headers: headers, as: :json
      data = response.parsed_body.fetch("result")
      expect(data["address"]).to end_with("@inbox.example")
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
end
