# frozen_string_literal: true

require "rails_helper"

# Independent acceptance coverage. Sources: EMA-15 AC1-AC4 and its no-prefix rule.
# Existing account fixtures are reused. No supplied shared harness covers the AI
# evidence boundary, so setup stays local and only the external AI client is stubbed.
RSpec.describe "EMA-15 journey AI evidence", type: :model do
  fixtures :accounts

  let(:report) do
    accounts(:default_account).journey_reports.create!(
      brand: "Cliffs", slug: "ema-15-evidence", week_of: JourneyReport.current_week
    )
  end
  let(:subscriber) do
    report.profiles.create!(label: "Subscriber", address_digest: JourneyProfile.digest("ei-#{'c' * 32}@inbox.example"))
  end
  let(:shopper) do
    report.profiles.create!(label: "Shopper", address_digest: JourneyProfile.digest("ei-#{'d' * 32}@inbox.example"))
  end
  let(:bounded_alias) { /(?<![A-Za-z0-9_-])maple-lantern(?![A-Za-z0-9_-])/i }

  def evidence_event(body:, profile: subscriber, kind: "email", at: Time.utc(2026, 12, 13, 12), subject: "A welcome offer")
    profile.events.create!(
      kind: kind, subject: subject, body: body, occurred_at: at,
      delivery_digest: kind == "email" ? SecureRandom.hex(32) : nil
    )
  end

  def evidence_at_ai_boundary(events)
    stored_bodies = events.to_h { |event| [event.id, event.reload.body] }
    captured_prompt = nil
    client = instance_double(Ai::Clients::RubyLLM, ask: {
      title: "A welcome offer", intro: "The observed sequence.",
      findings: [{ heading: "The evidence", text: "The sequence includes an email.", sources: events.map(&:id) }]
    }.to_json)
    allow(Ai::Client).to receive(:from_prompt) do |prompt|
      captured_prompt = prompt
      client
    end

    Journeys::Edition.build(report)

    expect(Ai::Client).to have_received(:from_prompt).once
    expect(client).to have_received(:ask).once
    expect(captured_prompt.account).to eq(report.account)
    expect(captured_prompt.content).to include(report.brand)
    events.each { |event| expect(event.reload.body).to eq(stored_bodies.fetch(event.id)) }
    rows = JSON.parse(captured_prompt.content.lines.reject { |line| line.strip.empty? }.last)
    expect(rows).to be_an(Array)
    rows.each { |row| expect(row.fetch("text").length).to be <= 1200 }
    rows
  end

  describe "Journeys::Edition.build(report)" do
    it "sends the exact safe prefix at the AI boundary (EMA-15 AC1)" do
      event = evidence_event(body: ("X " * 593) + ".maple-lantern-extra")
      rows = evidence_at_ai_boundary([event])

      expect(rows.map { |row| row.fetch("id") }).to eq([event.id])
      text = rows.sole.fetch("text")
      expect(text).to eq(("X " * 593).rstrip)
      expect(text.length).to eq(1185)
      expect(text).not_to match(bounded_alias)
      expect(Nokogiri::HTML5.fragment(text).text).not_to match(bounded_alias)
    end

    it "shortens ordinary prose without an ellipsis (EMA-15 AC2)" do
      event = evidence_event(body: "Free shipping. " * 81)
      rows = evidence_at_ai_boundary([event])

      expect(rows.sole.fetch("text")).to eq(("Free shipping. " * 80).rstrip)
      expect(rows.sole.fetch("text").length).to eq(1199)
    end

    it "returns fitting nonmatches and exactly 1200 characters verbatim (EMA-15 AC3)" do
      bodies = ["15% off; maple-lantern-extra; Free shipping at $75", ("X " * 599) + "OK"]
      events = bodies.map { |body| evidence_event(body: body) }
      rows = evidence_at_ai_boundary(events)

      expect(rows.map { |row| row.fetch("id") }).to eq(events.map(&:id))
      expect(rows.map { |row| row.fetch("text") }).to eq(bodies)
    end

    it "retains every row and its metadata in timestamp/id order across profiles (EMA-15 AC4)" do
      start = Time.utc(2026, 12, 13, 12)
      late = evidence_event(body: "Late offer.", profile: shopper, at: start + 3.hours, subject: "Last offer")
      early = evidence_event(body: "Added a backpack.", kind: "cart", at: start, subject: "Cart activity")
      first_tie = evidence_event(body: "Viewed a backpack.", profile: shopper, kind: "browse", at: start + 1.hour, subject: "Browse activity")
      second_tie = evidence_event(body: "Clicked an offer.", kind: "click", at: start + 1.hour, subject: "Click activity")
      events = [late, early, first_tie, second_tie]
      rows = evidence_at_ai_boundary(events)
      chronological = [early, first_tie, second_tie, late]

      expect(rows.map { |row| row.fetch("id") }).to eq(chronological.map(&:id))
      expected = chronological.map do |event|
        {
          "id" => event.id, "profile" => event.journey_profile.label, "type" => event.kind,
          "at" => event.reload.occurred_at.iso8601, "subject" => event.subject, "text" => event.body
        }
      end
      expect(rows).to eq(expected)
    end

    it "keeps the event row with empty text when no prefix fits (EMA-15 settled rule)" do
      event = evidence_event(body: "Z" * 1201)
      rows = evidence_at_ai_boundary([event])

      expect(rows.map { |row| row.fetch("id") }).to eq([event.id])
      expect(rows.sole.fetch("text")).to eq("")
    end
  end
end
