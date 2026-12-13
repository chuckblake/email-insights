# frozen_string_literal: true

require "rails_helper"

# Independent acceptance coverage. Sources: EMA-13 AC1-AC4 and its empty-field contract.
# Reuses AuthenticationHelpers and the publication request spec's fixture/lifecycle setup.
# There is no shared journey fixture harness in spec/support.
RSpec.describe "EMA-13 stored journey evidence", type: :request do
  include ActiveJob::TestHelper
  fixtures :accounts, :users

  let(:staff) { users(:admin_user) }
  let(:staff_headers) { { "Authorization" => "Bearer #{staff.generate_api_key!}" } }
  let(:hook_headers) do
    { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("postmark", "hook-secret") }
  end
  let(:address) { "ei-#{'a' * 32}@inbox.example" }
  let(:report) do
    staff.account.journey_reports.create!(brand: "Cliffs", slug: "ema-13-evidence", week_of: JourneyReport.current_week)
  end
  let(:profile) { report.profiles.create!(label: "Subscriber", address_digest: JourneyProfile.digest(address)) }
  let(:bounded_alias) { /(?<![A-Za-z0-9_-])maple-lantern(?![A-Za-z0-9_-])/i }

  around do |example|
    keys = %w[JOURNEY_INBOUND_DOMAIN POSTMARK_INBOUND_SECRET JOURNEYS_PAID_ONLY]
    previous = ENV.to_h.slice(*keys)
    ENV.update("JOURNEY_INBOUND_DOMAIN" => "inbox.example", "POSTMARK_INBOUND_SECRET" => "hook-secret", "JOURNEYS_PAID_ONLY" => "false")
    travel_to(Time.find_zone!(JourneyReport::ZONE).local(2026, 12, 14, 9, 15))
    example.run
  ensure
    travel_back
    keys.each { |key| ENV[key] = previous[key] }
  end

  before do
    clear_enqueued_jobs
    clear_performed_jobs
  end
  after do
    clear_enqueued_jobs
    clear_performed_jobs
  end

  def deliver_subject(subject)
    profile
    expect do
      post "/webhooks/postmark", params: {
        OriginalRecipient: address, MessageID: "ema-13-mail", Subject: subject, TextBody: "A welcome offer."
      }, headers: hook_headers, as: :json
    end.to change(profile.events.email, :count).by(1)
    expect(response).to have_http_status(:ok)
    profile.events.email.sole.reload
  end

  def record_body(body: nil)
    parameters = {
      profile_id: profile.id, kind: "cart", subject: "Added a backpack", occurred_at: Time.current.iso8601
    }
    parameters[:body] = body unless body.nil?
    expect do
      post "/api/v1/journeys/#{report.id}/event", params: parameters, headers: staff_headers, as: :json
    end.to change(report.events, :count).by(1)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include("ok" => true, "result" => include("id" => a_kind_of(Integer)))
    report.events.find(response.parsed_body.fetch("result").fetch("id")).reload
  end

  def publish_evidence(events)
    events.select { |event| event.kind == "email" }.each do |event|
      event.create_frame!(thumbnail: "synthetic thumbnail", screenshot: "synthetic screenshot")
    end
    client = instance_double(Ai::Clients::RubyLLM, ask: {
      title: "A welcome offer", intro: "The observed sequence.",
      findings: [{ heading: "The evidence", text: "The sequence includes email and activity.", sources: events.map(&:id) }]
    }.to_json)
    allow(Ai::Client).to receive(:from_prompt).and_return(client)

    perform_enqueued_jobs(only: JourneyEditionJob) do
      post "/api/v1/journeys/#{report.id}/transition", params: { operation: "generate" }, headers: staff_headers, as: :json
      expect(response).to have_http_status(:ok)
    end
    %w[approve publish].each do |operation|
      post "/api/v1/journeys/#{report.id}/transition", params: { operation: operation }, headers: staff_headers, as: :json
      expect(response).to have_http_status(:ok)
    end
    expect(report.reload).to be_published
  end

  describe "POST evidence, GET /api/v1/journeys/:id and GET /reports/:slug" do
    context "as authenticated delivery, staff and an eligible signed-in reader" do
      it "safely stores both cuts and reads back both events by id (EMA-13 AC1-AC3)" do
        expected_subject = ("X " * 118).rstrip
        expected_body = ("X " * 2493).rstrip
        email = deliver_subject(("X " * 118) + ".maple-lantern-extra")
        observation = record_body(body: ("X " * 2493) + ".maple-lantern-extra")

        expect(email.subject).to eq(expected_subject)
        expect(email.subject.length).to eq(235)
        expect(observation.body).to eq(expected_body)
        expect(observation.body.length).to eq(4985)
        [email, observation].each do |event|
          [event.subject, event.body].each do |field|
            expect(field).not_to match(bounded_alias)
            expect(Nokogiri::HTML5.fragment(field).text).not_to match(bounded_alias)
          end
        end

        get "/api/v1/journeys/#{report.id}", headers: staff_headers, as: :json
        expect(response).to have_http_status(:ok)
        expect(response.headers["Cache-Control"]).to eq("private, no-store")
        rows = response.parsed_body.fetch("result").fetch("events")
        expect(rows.map { |row| row.fetch("id") }).to eq([email.id, observation.id])
        [email, observation].each do |event|
          row = rows.find { |candidate| candidate.fetch("id") == event.id }
          expect(row).to include("subject" => event.subject, "body" => event.body)
          %w[subject body].each do |field|
            expect(row.fetch(field)).not_to match(bounded_alias)
            expect(Nokogiri::HTML5.fragment(row.fetch(field)).text).not_to match(bounded_alias)
          end
        end

        publish_evidence([email, observation])
        sign_in_as(users(:regular_user))
        get "/reports/#{report.slug}"
        expect(response).to have_http_status(:ok)
        document = Nokogiri::HTML5.parse(response.body)
        [email, observation].each do |event|
          entry = document.at_css("#event-#{event.id}")
          expect(entry).to be_present
          expect(entry.to_html).not_to match(bounded_alias)
          expect(entry.text).not_to match(bounded_alias)
        end
        expect(document.at_css("#event-#{email.id}").text).to include(expected_subject)
        entries = document.css("#event-#{email.id}, #event-#{observation.id}")
        expect(entries.map { |node| node["id"] }).to eq(["event-#{email.id}", "event-#{observation.id}"])
      end

      it "preserves fitting nonmatches exactly at both storage boundaries (EMA-13 AC4)" do
        text = "15% off; maple-lantern-extra; Free shipping at $75"
        email = deliver_subject(text)
        observation = record_body(body: text)

        expect(email.reload.subject).to eq(text)
        expect(observation.reload.body).to eq(text)
      end

      it "retains the blank-subject fallback and the absent-body default (EMA-13 observable contract)" do
        expect(deliver_subject("   ").subject).to eq("Untitled email")
        expect(record_body.body).to eq("")
      end
    end
  end
end
