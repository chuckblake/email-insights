# frozen_string_literal: true

require "rails_helper"

# Independent acceptance coverage. Sources: EMA-14 AC1-AC4 and settled excerpt rules.
# Reuses AuthenticationHelpers and the publication request spec's fixture/lifecycle setup.
# No shared journey fixture harness exists; no substring-only privacy helper is used.
RSpec.describe "EMA-14 published report excerpts", type: :request do
  include ActiveJob::TestHelper
  fixtures :accounts, :users

  let(:staff) { users(:admin_user) }
  let(:staff_headers) { { "Authorization" => "Bearer #{staff.generate_api_key!}" } }
  let(:report) do
    staff.account.journey_reports.create!(brand: "Cliffs", slug: "ema-14-excerpts", week_of: JourneyReport.current_week)
  end
  let(:profile) do
    report.profiles.create!(label: "Subscriber", address_digest: JourneyProfile.digest("ei-#{'b' * 32}@inbox.example"))
  end
  let(:bounded_alias) { /(?<![A-Za-z0-9_-])maple-lantern(?![A-Za-z0-9_-])/i }

  around do |example|
    previous = ENV["JOURNEYS_PAID_ONLY"]
    ENV["JOURNEYS_PAID_ONLY"] = "false"
    travel_to(Time.find_zone!(JourneyReport::ZONE).local(2026, 12, 14, 9, 15))
    example.run
  ensure
    travel_back
    ENV["JOURNEYS_PAID_ONLY"] = previous
  end

  before do
    clear_enqueued_jobs
    clear_performed_jobs
  end
  after do
    clear_enqueued_jobs
    clear_performed_jobs
  end

  def read_published_bodies(*bodies)
    events = bodies.each_with_index.map do |body, index|
      event = profile.events.create!(
        kind: "email", subject: "Offer #{index + 1}", body: body,
        occurred_at: Time.current + index.minutes, delivery_digest: Digest::SHA256.hexdigest("ema-14-#{index}")
      )
      event.create_frame!(thumbnail: "synthetic thumbnail", screenshot: "synthetic screenshot")
      event
    end
    client = instance_double(Ai::Clients::RubyLLM, ask: {
      title: "A welcome offer", intro: "The observed sequence.",
      findings: [{ heading: "The evidence", text: "The messages show an offer.", sources: events.map(&:id) }]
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
    sign_in_as(users(:regular_user))
    get "/reports/#{report.slug}"
    expect(response).to have_http_status(:ok)
    events.each_with_index { |event, index| expect(event.reload.body).to eq(bodies.fetch(index)) }
    [Nokogiri::HTML5.parse(response.body), events]
  end

  def excerpt_for(document, event)
    paragraph = document.at_css("#event-#{event.id} > div > p")
    expect(paragraph).to be_present
    expect(paragraph.text.length).to be <= 260
    paragraph
  end

  describe "GET /reports/:slug" do
    context "as an eligible signed-in reader" do
      it "drops the unsafe final word before adding the omission text (EMA-14 AC1)" do
        lead = ("X " * 120) + "OK "
        body = lead + ".maple-lantern-extra"
        document, events = read_published_bodies(body)

        expect(excerpt_for(document, events.sole).text).to eq(lead.rstrip + "...")
        expect(response.body).not_to match(bounded_alias)
        expect(document.text).not_to match(bounded_alias)
        expect(document.css("dialog").map(&:text).join("\n")).to include(body)
      end

      it "keeps fitting text, including a nonmatch and the exact limit (EMA-14 AC2)" do
        bodies = ["15% off; maple-lantern-extra; Free shipping at $75", ("X " * 129) + "OK"]
        document, events = read_published_bodies(*bodies)

        events.zip(bodies).each do |event, expected|
          expect(excerpt_for(document, event).text).to eq(expected)
        end
      end

      it "keeps the exact prose prefix, punctuation and spacing (EMA-14 AC3)" do
        document, events = read_published_bodies("Free shipping. " * 20)

        expect(excerpt_for(document, events.sole).text).to eq(("Free shipping. " * 17).rstrip + "...")
      end

      it "shows stored markup as escaped literal text in the excerpt (EMA-14 AC4)" do
        body = "<b>Offer</b> & " + ("Free shipping. " * 20)
        document, events = read_published_bodies(body)
        paragraph = excerpt_for(document, events.sole)

        expect(paragraph.text).to eq(("<b>Offer</b> & " + ("Free shipping. " * 16)).rstrip + "...")
        expect(paragraph.css("b")).to be_empty
        expect(paragraph.to_html).to include("&lt;b&gt;Offer&lt;/b&gt; &amp;")
      end

      it "omits excerpt paragraphs for empty and whitespace-only bodies (EMA-14 settled rule)" do
        document, events = read_published_bodies("", " \n\t ")

        events.each do |event|
          expect(document.at_css("#event-#{event.id}")).to be_present
          expect(document.at_css("#event-#{event.id} > div > p")).to be_nil
        end
      end

      it "shows only omission text when no complete prefix fits (EMA-14 settled rule)" do
        document, events = read_published_bodies("Z" * 261)

        expect(excerpt_for(document, events.sole).text).to eq("...")
      end
    end
  end
end
