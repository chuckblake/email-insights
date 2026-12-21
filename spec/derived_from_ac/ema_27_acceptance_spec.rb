# frozen_string_literal: true

require "rails_helper"

RSpec.describe "EMA-27 admin tracking event history", type: :request do
  fixtures :accounts, :users

  # Reuse AuthenticationHelpers from rails_helper and the account/user fixtures.
  # No supplied shared support case or fixture builds journey histories.
  # Journey records use the public fixture interface in the accepted plan.
  # Interpretation: _top and advance attributes express the navigation contract
  # at this request boundary; these examples do not simulate browser Back.

  let(:member) { users(:regular_user) }
  let(:tracking_address) { "ei-0123456789abcdef0123456789abcdef@journey.example.test" }
  let(:report) { create_report(account: accounts(:other_account)) }
  let(:profile) { create_profile(report: report, label: "History recipient", address: tracking_address) }
  let(:receipt_time) { Time.iso8601("2026-12-20T08:09:10.456-05:00") }

  def create_report(account:, status: :collecting)
    @report_sequence = (@report_sequence || 0) + 1
    account.journey_reports.create!(
      brand: "Acceptance Atelier #{@report_sequence}",
      slug: "ema27-#{SecureRandom.hex(8)}",
      week_of: Date.new(2090, 1, 2).beginning_of_week(:monday) + @report_sequence.weeks,
      status: status
    )
  end

  def create_profile(report:, label:, address: "ei-#{SecureRandom.hex(16)}@journey.example.test")
    report.profiles.create!(label: label, address_digest: JourneyProfile.digest(address))
  end

  def create_event(profile:, subject:, kind: :email, occurred_at: receipt_time)
    attributes = { subject: subject, kind: kind, occurred_at: occurred_at }
    attributes[:delivery_digest] = SecureRandom.hex(32) if kind.to_s == "email"
    profile.events.create!(attributes)
  end

  def document
    Nokogiri::HTML5(response.body)
  end

  def history_frame
    document.at_css("turbo-frame#admin_journey_events_table")
  end

  def history_rows
    document.css("turbo-frame#admin_journey_events_table .admin-table__row")
  end

  def row_values
    history_rows.map do |row|
      row.css(".admin-table__cell").map { |cell| cell.text.squish }
    end
  end

  def expected_values(events)
    events.map { |event| [event.occurred_at.utc.iso8601, event.kind, event.subject] }
  end

  def expect_refusal_without_history(event)
    expect(response).to have_http_status(:found)
    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq("Not authorized.")
    expect(response.body).not_to include(profile.label, event.subject, profile.address_digest, tracking_address)
    expect(document.css(".admin-table__row")).to be_empty
  end

  describe "GET /admin/journey_profiles/:journey_profile_id/events" do
    context "as staff without the admin role" do
      before do
        member.update!(role: :user, staff: true)
        sign_in_as(member)
      end

      # Source: EMA-27 AC1; observable column, UTC and profile-scoping contracts.
      it "shows all seven stored kinds in receipt order and breaks tied times by descending event id" do
        registration = create_event(profile: profile, kind: :registration, subject: "Registered", occurred_at: receipt_time - 2.days)
        tied_click = create_event(profile: profile, kind: :click, subject: "Clicked an offer")
        newest = create_event(profile: profile, subject: "Newest receipt", occurred_at: receipt_time + 1.day)
        browse = create_event(profile: profile, kind: :browse, subject: "Browsed a category", occurred_at: receipt_time - 1.day)
        cart = create_event(profile: profile, kind: :cart, subject: "Added to cart", occurred_at: receipt_time - 1.hour)
        gap = create_event(profile: profile, kind: :gap, subject: "Observed a gap", occurred_at: receipt_time - 3.days)
        tied_website = create_event(profile: profile, kind: :website, subject: "Viewed the website")

        sibling = create_profile(report: report, label: "Excluded recipient")
        excluded_sibling = create_event(profile: sibling, subject: "Private sibling receipt")
        other_report = create_report(account: accounts(:default_account))
        other_profile = create_profile(report: other_report, label: "Other report recipient")
        excluded_report = create_event(profile: other_profile, subject: "Private other report receipt")

        get admin_journey_profile_events_path(profile)

        expect(response).to have_http_status(:ok)
        expect(document.at_css("h1").text.squish).to eq(profile.label)
        expect(history_frame).to be_present
        expect(history_frame.css(".admin-table__header-cell").map { |cell| cell.text.squish }).to eq(%w[Time Kind Subject])
        expect(row_values).to eq(expected_values([newest, tied_website, tied_click, cart, browse, registration, gap]))
        expect(row_values[1][0]).to eq("2026-12-20T13:09:10Z")
        expect(response.body).not_to include(excluded_sibling.subject, excluded_report.subject)
      end

      # Source: EMA-27 AC1 and the observable cross-account/status contract.
      %i[default_account other_account].each do |account_fixture|
        %i[collecting published withdrawn].each do |status|
          it "opens a #{status} history in #{account_fixture}" do
            requested_report = create_report(account: accounts(account_fixture), status: status)
            requested_profile = create_profile(report: requested_report, label: "Requested recipient")
            event = create_event(profile: requested_profile, subject: "Stored receipt for #{status}")

            get admin_journey_profile_events_path(requested_profile)

            expect(response).to have_http_status(:ok)
            expect(document.at_css("h1").text.squish).to eq(requested_profile.label)
            expect(row_values).to eq(expected_values([event]))
          end
        end
      end

      # Source: EMA-27 AC1, including events outside a published edition.
      it "includes stored events that the published edition does not select" do
        selected = create_event(profile: profile, subject: "Selected receipt", occurred_at: receipt_time - 1.hour)
        unselected = create_event(profile: profile, kind: :cart, subject: "Observation outside the edition")
        report.update!(status: :published, published_at: receipt_time, edition: { "event_ids" => [selected.id] })

        get admin_journey_profile_events_path(profile)

        expect(response).to have_http_status(:ok)
        expect(row_values).to eq(expected_values([unselected, selected]))
      end

      # Source: EMA-27 AC1, empty-profile boundary.
      it "shows the requested label and no rows for an empty profile" do
        populated = create_profile(report: report, label: "Populated recipient")
        excluded = create_event(profile: populated, subject: "Not an empty profile receipt")

        get admin_journey_profile_events_path(profile)

        expect(response).to have_http_status(:ok)
        expect(document.at_css("h1").text.squish).to eq(profile.label)
        expect(history_frame).to be_present
        expect(history_rows).to be_empty
        expect(response.body).not_to include(excluded.subject)
      end

      # Source: EMA-27 AC2; AC3 also applies to email links on later pages.
      it "pages 21 tied events by descending id with entry counts and history-advancing links" do
        events = Array.new(21) do |index|
          create_event(profile: profile, subject: "Paged receipt #{index + 1}")
        end

        get admin_journey_profile_events_path(profile)

        expect(response).to have_http_status(:ok)
        expect(row_values).to eq(expected_values(events.reverse.first(20)))
        expect(history_frame.text.squish).to match(/\b1\s*[-–]\s*20 of 21\b/)
        page_two = history_frame.at_css('nav[aria-label="Pagination"] a[href$="?page=2"]')
        expect(page_two).to be_present
        expect(page_two["data-turbo-action"]).to eq("advance")

        get page_two["href"], headers: { "Turbo-Frame" => "admin_journey_events_table" }

        expect(response).to have_http_status(:ok)
        expect(history_frame).to be_present
        expect(row_values).to eq(expected_values([events.first]))
        expect(history_frame.text.squish).to match(/\b21\s*[-–]\s*21 of 21\b/)
        subject_link = history_rows.first.css(".admin-table__cell")[2].at_css("a")
        expect(subject_link["href"]).to eq(admin_journey_profile_event_path(profile, events.first))
        expect(subject_link["data-turbo-frame"]).to eq("_top")
      end

      # Source: EMA-27 AC3; settled decision to keep complete stored subjects.
      it "escapes complete email subjects and links only emails to their own detail outside the frame" do
        subject = "Offer <em>now</em> & more " + ("Complete stored copy " * 8) + "final words"
        email = create_event(profile: profile, subject: subject)
        observations = %i[registration browse cart click website gap].map do |kind|
          create_event(profile: profile, kind: kind, subject: "#{kind} <em>plain subject</em> & more")
        end

        get admin_journey_profile_events_path(profile)

        expect(response).to have_http_status(:ok)
        ([email] + observations).each do |event|
          row = history_rows.find { |candidate| candidate.css(".admin-table__cell")[2].text.squish == event.subject }
          expect(row).to be_present
          subject_cell = row.css(".admin-table__cell")[2]
          expect(subject_cell.text.squish).to eq(event.subject)
          expect(subject_cell.css("em")).to be_empty
          if event.kind == "email"
            expect(subject_cell.css("a").size).to eq(1)
            link = subject_cell.at_css("a")
            expect(link.text.squish).to eq(event.subject)
            expect(link["href"]).to eq(admin_journey_profile_event_path(profile, event))
            expect(link["data-turbo-frame"]).to eq("_top")
          else
            expect(subject_cell.css("a")).to be_empty
          end
        end
      end

      # Source: EMA-27 AC3, tracking-address and digest nondisclosure.
      it "shows scrubbed subjects without disclosing addresses, aliases or stored digests" do
        email = create_event(profile: profile, subject: "Scrubbed [redacted] receipt")

        get admin_journey_profile_events_path(profile)

        expect(response).to have_http_status(:ok)
        expect(row_values).to eq(expected_values([email]))
        expect(response.body).not_to include(
          tracking_address,
          tracking_address.split("@").first,
          profile.address_digest,
          email.delivery_digest
        )
      end

      # Source: EMA-27 AC4, missing-profile response.
      it "returns 404 for a missing profile" do
        event = create_event(profile: profile, subject: "Existing private receipt")
        missing_id = JourneyProfile.maximum(:id).to_i + 1

        get admin_journey_profile_events_path(missing_id)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(profile.label, event.subject)
      end
    end

    context "as a guest" do
      # Source: EMA-27 AC4, specified guest refusal without event data.
      it "redirects to the root with the authorization alert and no history" do
        event = create_event(profile: profile, subject: "Private guest refusal receipt")

        get admin_journey_profile_events_path(profile)

        expect_refusal_without_history(event)
      end
    end

    context "as a non-staff member" do
      # Source: EMA-27 AC4; staff permission is independent of product role.
      %i[user admin].each do |role|
        it "refuses the #{role} role with the specified redirect, alert and no history" do
          member.update!(role: role, staff: false)
          sign_in_as(member)
          event = create_event(profile: profile, subject: "Private member refusal receipt")

          get admin_journey_profile_events_path(profile)

          expect_refusal_without_history(event)
        end
      end
    end
  end

  describe "non-GET /admin/journey_profiles/:journey_profile_id/events" do
    # Source: EMA-27 GET-only constraint; no collection mutation routes.
    %i[post put patch delete].each do |verb|
      it "has no #{verb.to_s.upcase} collection route" do
        expect do
          Rails.application.routes.recognize_path(admin_journey_profile_events_path(profile), method: verb)
        end.to raise_error(ActionController::RoutingError)
      end
    end
  end

  describe "GET /support" do
    let(:guidance) { "Select an email subject in the event history to read it." }

    context "as staff" do
      # Source: EMA-27 observable contract, staff-only #overview guidance.
      it "explains how to read an email from the event history" do
        member.update!(role: :user, staff: true)
        sign_in_as(member)

        get "/support"

        expect(response).to have_http_status(:ok)
        expect(document.at_css("#overview").text.squish).to include(guidance)
      end
    end

    context "as a non-staff member" do
      # Source: EMA-27 observable contract, staff-only #overview guidance.
      it "omits the staff event-history instruction" do
        sign_in_as(member)

        get "/support"

        expect(response).to have_http_status(:ok)
        expect(document.at_css("#overview").text.squish).not_to include(guidance)
      end
    end
  end
end
