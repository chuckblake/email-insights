require "system_helper"

# Independently derived from EMA-29 and the plan's Acceptance test interfaces.
# Harnesses: AuthenticationHelpers for requests; SystemAuthenticationHelpers and
# system_helper's Cuprite configuration for the Turbo/Back workflow.
# No shared journey fixture was supplied. Reuse account/user fixtures and create
# only synthetic journey records through the public setup interfaces in the plan.
# Ambiguities: none. The sidebar, mailers icon, active states, staff-only guidance,
# pagination size and full-page targets are specified by the supplied contract.
RSpec.shared_context "EMA-29 synthetic journey records" do
  fixtures :accounts, :users

  let(:staff) do
    users(:regular_user).tap { |user| user.update!(role: :user, staff: true) }
  end

  def create_acceptance_report(number)
    accounts(:other_account).journey_reports.create!(
      brand: "Acceptance Brand #{number}",
      status: :collecting,
      slug: "ema-29-acceptance-#{number}",
      week_of: Date.new(2040, 1, 2).beginning_of_week + number.weeks,
      created_at: Time.utc(2026, 1, 1) + number.days
    )
  end

  def create_acceptance_profile(report, label: "Acceptance tracking label")
    report.profiles.create!(
      label: label,
      address_digest: JourneyProfile.digest("ema29-#{report.id}-#{label.parameterize}@inbox.example")
    )
  end

  def create_acceptance_email(profile, subject: "Acceptance received message")
    profile.events.create!(
      kind: :email,
      subject: subject,
      body: "Stored message body for #{subject}.",
      occurred_at: Time.utc(2026, 1, 1, 1),
      delivery_digest: Digest::SHA256.hexdigest("ema29-#{profile.id}-#{subject}")
    )
  end
end

RSpec.describe "EMA-29 journey navigation acceptance", type: :request do
  include_context "EMA-29 synthetic journey records"

  def expect_report_brand_links(document, reports)
    rows = document.all("turbo-frame#admin_journey_reports_table .admin-table__row")
    cells = rows.map { |row| row.find(".admin-table__cell", match: :first) }
    expect(cells.map { |cell| cell.text.strip }).to match_array(reports.map(&:brand))

    cells.each do |cell|
      expect(cell).to have_css("a", count: 1)
      link = cell.find("a")
      report = reports.find { |candidate| candidate.brand == cell.text.strip }
      expect(report).not_to be_nil
      next unless report

      expect(link.text.strip).to eq(report.brand)
      expect(link[:href]).to eq(admin_journey_report_path(report))
      expect(link["data-turbo-frame"]).to eq("_top")
      expect(link["data-turbo-method"]).to be_nil
      expect(link[:target]).to be_nil
    end
  end

  describe "GET /admin" do
    context "as staff without the admin role" do
      before { sign_in_as(staff) }

      # Source: EMA-29 AC1; observable sidebar contract and settled icon decision.
      it "offers Journeys in Primary navigation with the existing icon and label pattern",
        source_criterion: "EMA-29/AC1" do
        get admin_root_path

        expect(response).to have_http_status(:ok)
        document = Capybara.string(response.body)
        selector = "nav[aria-label='Primary navigation'] a.admin-sidebar__nav-link[href='#{admin_journey_reports_path}']"
        expect(document).to have_css(selector, count: 1)
        link = document.find(selector)
        expect(link).to have_css(".tabler-mail-outline.admin-sidebar__nav-icon", count: 1)
        expect(link).to have_css(".admin-sidebar__nav-label[data-sidebar-target='label']", text: "Journeys", exact_text: true, count: 1)
        expect(link[:class].to_s.split).not_to include("active")
        expect(link["data-turbo-method"]).to be_nil
        expect(link[:target]).to be_nil

        get link[:href]

        expect(response).to have_http_status(:ok)
        expect(Capybara.string(response.body)).to have_css("turbo-frame#admin_journey_reports_table")
      end
    end
  end

  describe "GET /admin/journey_reports and its linked journey pages" do
    context "as staff without the admin role" do
      before { sign_in_as(staff) }

      # Source: EMA-29 AC1/AC3; settled active-link convention for reports/events.
      it "keeps Journeys active throughout the report, profile history and email path",
        source_criterion: "EMA-29/AC1,EMA-29/AC3" do
        report = create_acceptance_report(0)
        profile = create_acceptance_profile(report)
        event = create_acceptance_email(profile)
        paths = [
          admin_journey_reports_path,
          admin_journey_report_path(report),
          admin_journey_profile_events_path(profile),
          admin_journey_profile_event_path(profile, event)
        ]

        paths.each do |path|
          get path

          expect(response).to have_http_status(:ok)
          document = Capybara.string(response.body)
          expect(document).to have_css(
            "nav[aria-label='Primary navigation'] a.admin-sidebar__nav-link.active[href='#{admin_journey_reports_path}']",
            text: "Journeys", count: 1
          )
        end
      end

      # Source: EMA-29 AC2; each row uses its own ID, including page two, with _top.
      it "links every brand to its own full-page report on both report-list pages",
        source_criterion: "EMA-29/AC2" do
        reports = 21.times.map { |number| create_acceptance_report(number) }

        get admin_journey_reports_path

        expect(response).to have_http_status(:ok)
        document = Capybara.string(response.body)
        expect_report_brand_links(document, reports.drop(1))
        pagination = document.find(
          "turbo-frame#admin_journey_reports_table nav[aria-label='Pagination'] a[href$='?page=2']",
          text: "2", exact_text: true
        )
        expect(pagination["data-turbo-action"]).to eq("advance")

        get pagination[:href]

        expect(response).to have_http_status(:ok)
        document = Capybara.string(response.body)
        expect_report_brand_links(document, [reports.first])
        brand_link = document.find("turbo-frame#admin_journey_reports_table .admin-table__row a", text: reports.first.brand, exact_text: true)

        get brand_link[:href]

        expect(response).to have_http_status(:ok)
        expect(Capybara.string(response.body)).to have_css("h1", text: reports.first.brand, exact_text: true)
      end
    end
  end

  describe "GET /support" do
    let(:guidance) { "In Admin, open Journeys and select a brand to see its tracking addresses." }

    context "as staff without the admin role" do
      # Source: EMA-29 AC1; exact staff Support overview guidance.
      it "explains the sidebar route in the overview", source_criterion: "EMA-29/AC1" do
        sign_in_as(staff)

        get "/support"

        expect(response).to have_http_status(:ok)
        expect(Capybara.string(response.body).find("#overview").text.squish).to include(guidance)
      end
    end

    [[:regular_user, "a non-staff member"], [:admin_user, "an admin without staff status"]].each do |fixture, description|
      context "as #{description}" do
        # Source: EMA-29 AC1; observable contract confines guidance to staff.
        it "omits the staff journey instructions", source_criterion: "EMA-29/AC1" do
          user = users(fixture)
          user.update!(staff: false)
          sign_in_as(user)

          get "/support"

          expect(response).to have_http_status(:ok)
          expect(Capybara.string(response.body).find("#overview").text.squish).not_to include(guidance)
        end
      end
    end
  end
end

RSpec.describe "EMA-29 staff journey browser acceptance", type: :system do
  include_context "EMA-29 synthetic journey records"

  # Source: EMA-29 AC1/AC2/AC3. Cuprite is required for Turbo frame pagination
  # and real browser history. The shared system helper enables JavaScript errors.
  it "starts at the sidebar, restores page two with Back, and opens the matching received email",
    source_criterion: "EMA-29/AC1,EMA-29/AC2,EMA-29/AC3" do
    reports = 21.times.map { |number| create_acceptance_report(number) }
    report = reports.first
    profile = create_acceptance_profile(report)
    event = create_acceptance_email(profile)
    other_profile = create_acceptance_profile(report, label: "Different tracking label")
    other_event = create_acceptance_email(other_profile, subject: "Different received message")

    sign_in_as(staff)
    visit admin_root_path
    within("nav[aria-label='Primary navigation']") { click_link "Journeys", exact: true }

    expect(page).to have_current_path(admin_journey_reports_path)
    expect(page).to have_css("turbo-frame#admin_journey_reports_table")
    expect(page).to have_no_text("Content missing")

    within("turbo-frame#admin_journey_reports_table nav[aria-label='Pagination']") { click_link "2", exact: true }

    expect(page).to have_current_path(admin_journey_reports_path(page: 2))
    within("turbo-frame#admin_journey_reports_table") do
      expect(page).to have_link(report.brand, href: admin_journey_report_path(report), exact: true)
      expect(page).to have_no_link(reports.last.brand, exact: true)
      click_link report.brand, exact: true
    end

    expect(page).to have_current_path(admin_journey_report_path(report))
    expect(page).to have_css("h1", text: report.brand, exact_text: true)
    expect(page).to have_css("nav[aria-label='Primary navigation']")
    expect(page).to have_no_text("Content missing")

    page.go_back

    expect(page).to have_current_path(admin_journey_reports_path(page: 2))
    within("turbo-frame#admin_journey_reports_table") do
      expect(page).to have_link(report.brand, href: admin_journey_report_path(report), exact: true)
      expect(page).to have_no_link(reports.last.brand, exact: true)
      click_link report.brand, exact: true
    end

    expect(page).to have_current_path(admin_journey_report_path(report))
    expect(page).to have_css("h1", text: report.brand, exact_text: true)
    expect(page).to have_no_text("Content missing")
    click_link profile.label, href: admin_journey_profile_events_path(profile), exact: true

    expect(page).to have_current_path(admin_journey_profile_events_path(profile))
    expect(page).to have_css("h1", text: profile.label, exact_text: true)
    expect(page).to have_no_link(other_event.subject, exact: true)
    expect(page).to have_no_text("Content missing")
    click_link event.subject, href: admin_journey_profile_event_path(profile, event), exact: true

    expect(page).to have_current_path(admin_journey_profile_event_path(profile, event))
    expect(page).to have_css("h1", text: event.subject, exact_text: true)
    expect(page).to have_css("#journey-event-body", text: event.body)
    expect(page).to have_no_text(other_event.body)
    expect(page).to have_no_text("Content missing")
  end
end
