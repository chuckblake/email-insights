require "rails_helper"
require "digest"

# Independent acceptance coverage for EMA-25, authored from the acceptance
# criteria and the plan's public interface manifest before implementation.
# AC1: access; AC2: global totals; AC3: rows; AC4: activity/pagination;
# AC5: read-only controls and staff-only Support guidance.
# Reuses AuthenticationHelpers and the account/user fixtures. None of the
# supplied shared harnesses provides journey records, so synthetic records use
# the manifest's direct-create interface and transactional fixture cleanup.
RSpec.describe "EMA-25 journey report acceptance", type: :request do
  fixtures :accounts, :users

  around do |example|
    travel_to(Time.utc(2026, 12, 20, 18, 0, 0)) { example.run }
  end

  def sign_in_staff_without_admin_role
    user = users(:regular_user)
    user.update!(role: :user, staff: true)
    sign_in_as(user)
  end

  def create_report(brand:, account: accounts(:default_account), status: "collecting", created_at: Time.current)
    @report_sequence = (@report_sequence || 0) + 1
    JourneyReport.create!(
      account: account,
      brand: brand,
      slug: "ema25-acceptance-#{@report_sequence}",
      week_of: Date.new(2035, 1, 1) + @report_sequence.weeks,
      status: status,
      created_at: created_at
    )
  end

  def create_profile(report, label: "Newsletter signup")
    report.profiles.create!(
      label: label,
      address_digest: Digest::SHA256.hexdigest("ema25-#{report.slug}-#{label}@inbound.example")
    )
  end

  def create_event(profile, occurred_at:, kind: "email")
    @event_sequence = (@event_sequence || 0) + 1
    attributes = {
      kind: kind,
      subject: "EMA25 synthetic event #{@event_sequence}",
      occurred_at: occurred_at
    }
    if kind == "email"
      attributes[:delivery_digest] = Digest::SHA256.hexdigest("ema25-delivery-#{@event_sequence}")
    end
    profile.events.create!(attributes)
  end

  def document
    Nokogiri::HTML(response.body)
  end

  def text_of(node)
    node&.text.to_s.tr("\u00a0", " ").squish
  end

  def report_rows(page)
    page.css("turbo-frame#admin_journey_reports_table .admin-table__row").map do |row|
      row.css(".admin-table__cell").map { |cell| text_of(cell) }
    end
  end

  def stat_values(page)
    page.css(".admin-stat-card").to_h do |card|
      [text_of(card.at_css(".admin-stat-card__label")), text_of(card.at_css(".admin-stat-card__value"))]
    end
  end

  def expect_refused_report(report)
    expect(response).to have_http_status(:found)
    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq("Not authorized.")
    expect(response.body).not_to include(report.brand)
    expect(document.css(".admin-table__row")).to be_empty
  end

  describe "GET /admin/journey_reports" do
    context "as a guest" do
      it "refuses access without report data [EMA-25 AC1]" do
        report = create_report(brand: "EMA25 Private report")

        get admin_journey_reports_path

        expect_refused_report(report)
      end
    end

    context "as a non-staff member" do
      it "refuses access without report data [EMA-25 AC1]" do
        report = create_report(brand: "EMA25 Private report")
        user = users(:regular_user)
        user.update!(role: :user, staff: false)
        sign_in_as(user)

        get admin_journey_reports_path

        expect_refused_report(report)
      end
    end

    context "as an admin-role user without staff status" do
      it "refuses access without report data [EMA-25 AC1]" do
        report = create_report(brand: "EMA25 Private report")
        user = users(:admin_user)
        user.update!(role: :admin, staff: false)
        sign_in_as(user)

        get admin_journey_reports_path

        expect_refused_report(report)
      end
    end

    context "as staff without the admin role" do
      before { sign_in_staff_without_admin_role }

      it "opens an empty list with zero totals and no fictional report [EMA-25 AC1, AC2, AC3]" do
        get admin_journey_reports_path

        expect(response).to have_http_status(:ok)
        page = document
        expect(page.at_css("turbo-frame#admin_journey_reports_table")).to be_present
        expect(report_rows(page)).to be_empty
        expect(stat_values(page)).to include(
          "Reports" => "0",
          "Tracking addresses" => "0",
          "Emails received in the last 7 days" => "0"
        )
        expect(text_of(page.at_css("turbo-frame#admin_journey_reports_table"))).not_to include("Summit Supply")
      end

      it "shows six exact values per stored report across accounts and withdrawn status [EMA-25 AC3]" do
        busy = create_report(
          brand: "EMA25 Multiple emails",
          account: accounts(:other_account),
          status: "withdrawn",
          created_at: Time.new(2026, 12, 18, 23, 30, 0, "-05:00")
        )
        first = create_profile(busy, label: "First signup")
        second = create_profile(busy, label: "Second signup")
        create_event(first, occurred_at: 12.days.ago)
        create_event(first, occurred_at: 168.hours.ago)
        create_event(first, occurred_at: Time.new(2026, 12, 19, 22, 34, 56, "-05:00"))
        create_event(second, occurred_at: 2.days.ago)
        create_event(second, kind: "cart", occurred_at: Time.current)

        empty = create_report(
          brand: "EMA25 No profiles",
          created_at: Time.new(2026, 12, 19, 23, 30, 0, "-05:00")
        )
        silent = create_report(brand: "EMA25 Observations only", created_at: 3.days.ago)
        silent_profile = create_profile(silent)
        create_event(silent_profile, kind: "browse", occurred_at: Time.current)

        get admin_journey_reports_path

        expect(response).to have_http_status(:ok)
        page = document
        expect(page.css(".admin-table__header-cell").map { |cell| text_of(cell) }).to eq(
          ["Brand", "Account", "Tracking addresses", "Emails received", "Newest email", "Created"]
        )
        # Compare brand cell text independently of any current or future link.
        rows = report_rows(page)
        expect(rows.map(&:first)).to contain_exactly(busy.brand, empty.brand, silent.brand)
        expect(rows.find { |row| row.first == busy.brand }).to eq(
          [busy.brand, accounts(:other_account).name, "2", "4", "2026-12-20T03:34:56Z", "2026-12-19"]
        )
        expect(rows.find { |row| row.first == empty.brand }).to eq(
          [empty.brand, accounts(:default_account).name, "0", "0", "none", "2026-12-20"]
        )
        expect(rows.find { |row| row.first == silent.brand }).to eq(
          [silent.brand, accounts(:default_account).name, "1", "0", "none", "2026-12-17"]
        )
      end

      it "counts off-page records once and includes only emails in the inclusive 168-hour window [EMA-25 AC2, AC4]" do
        on_page = Array.new(20) do |index|
          create_report(brand: "EMA25 Page report #{index}", created_at: 1.day.ago + index.minutes)
        end
        create_event(create_profile(on_page[0]), occurred_at: Time.current)
        create_event(create_profile(on_page[1]), occurred_at: 1.second.from_now)
        off_page = create_report(
          brand: "EMA25 Off page withdrawn report",
          account: accounts(:other_account),
          status: "withdrawn",
          created_at: 20.days.ago
        )
        first = create_profile(off_page, label: "First signup")
        second = create_profile(off_page, label: "Second signup")
        create_event(first, occurred_at: 168.hours.ago)
        create_event(first, occurred_at: 168.hours.ago - 1.second)
        create_event(second, occurred_at: 6.days.ago)
        create_event(second, occurred_at: 10.days.ago)
        ["registration", "browse", "cart", "click", "website", "gap"].each do |kind|
          create_event(first, kind: kind, occurred_at: Time.current)
        end
        JourneyAddressReservation.create!(address_digest: Digest::SHA256.hexdigest("ema25-orphan-reservation"))

        get admin_journey_reports_path

        expect(response).to have_http_status(:ok)
        page_one = document
        expected_totals = {
          "Reports" => "21",
          "Tracking addresses" => "4",
          "Emails received in the last 7 days" => "3"
        }
        expect(stat_values(page_one)).to include(expected_totals)
        expected_first_page = [on_page[1], on_page[0]] + on_page.drop(2).reverse
        expect(report_rows(page_one).map(&:first)).to eq(expected_first_page.map(&:brand))
        frame = page_one.at_css("turbo-frame#admin_journey_reports_table")
        expect(frame).to be_present
        expect(text_of(frame)).to match(/\b1\s*[-–]\s*20\b.*\bof\s+21\b/)
        page_two_link = page_one.at_css(
          'turbo-frame#admin_journey_reports_table nav[aria-label="Pagination"] a[href$="?page=2"]'
        )
        expect(page_two_link).to be_present
        expect(page_two_link&.[]("data-turbo-action")).to eq("advance")
        # Follow the actual Pagination link. Fail clearly when it is absent.
        raise "EMA-25 AC4: no Pagination link to page 2" unless page_two_link

        get page_two_link["href"]

        expect(response).to have_http_status(:ok)
        page_two = document
        expect(stat_values(page_two)).to include(expected_totals)
        expect(report_rows(page_two)).to eq([
          [off_page.brand, accounts(:other_account).name, "2", "4", "2026-12-14T18:00:00Z", "2026-11-30"]
        ])
        frame_two = page_two.at_css("turbo-frame#admin_journey_reports_table")
        expect(frame_two).to be_present
        expect(text_of(frame_two)).to match(/\b21\s*[-–]\s*21\b.*\bof\s+21\b/)
      end

      it "orders by latest email or creation time and breaks every activity tie by descending report ID [EMA-25 AC4]" do
        recent_email = create_report(brand: "EMA25 Recent email", created_at: 10.days.ago)
        recent_profile = create_profile(recent_email)
        create_event(recent_profile, occurred_at: 9.days.ago)
        create_event(recent_profile, occurred_at: 1.day.ago)
        create_event(recent_profile, kind: "click", occurred_at: Time.current)
        recent_empty = create_report(brand: "EMA25 Recent empty", created_at: 12.hours.ago)

        tie_low = create_report(brand: "EMA25 Tied email low", created_at: 7.days.ago)
        create_event(create_profile(tie_low), occurred_at: 2.days.ago)
        tie_middle = create_report(brand: "EMA25 Tied observation", created_at: 2.days.ago)
        create_event(create_profile(tie_middle), kind: "website", occurred_at: Time.current)
        tie_high = create_report(brand: "EMA25 Tied email high", created_at: 8.days.ago)
        create_event(create_profile(tie_high), occurred_at: 2.days.ago)

        empty_low = create_report(brand: "EMA25 Tied empty low", created_at: 3.days.ago)
        empty_high = create_report(brand: "EMA25 Tied empty high", created_at: 3.days.ago)
        old_email = create_report(brand: "EMA25 New report old mail", created_at: 1.hour.ago)
        create_event(create_profile(old_email), occurred_at: 6.days.ago)

        get admin_journey_reports_path

        expect(response).to have_http_status(:ok)
        expect(report_rows(document).map(&:first)).to eq(
          [recent_empty, recent_email, tie_high, tie_middle, tie_low, empty_high, empty_low, old_email].map(&:brand)
        )
      end

      it "repeats reads without changing journey records or exposing mutation controls or address digests [EMA-25 AC5]" do
        report = create_report(brand: "EMA25 Read only report")
        profile = create_profile(report)
        event = create_event(profile, occurred_at: 1.hour.ago)
        reservation = JourneyAddressReservation.create!(
          address_digest: Digest::SHA256.hexdigest("ema25-retained-reservation")
        )

        expect do
          2.times do
            get admin_journey_reports_path

            expect(response).to have_http_status(:ok)
            page = document
            expect(page.at_css("turbo-frame#admin_journey_reports_table")).to be_present
            scopes = page.css("turbo-frame#admin_journey_reports_table, .admin-stat-card")
            scopes.each do |scope|
              expect(scope.css("form, button, input, [data-turbo-method], [data-method]:not([data-method='get'])")).to be_empty
            end
            expect(response.body).not_to include(profile.address_digest, reservation.address_digest)
            expect(response.body).not_to include("ema25-#{report.slug}-Newsletter signup@inbound.example")
          end
        end.not_to change {
          [
            JourneyReport.count, JourneyProfile.count, JourneyEvent.count, JourneyAddressReservation.count,
            report.reload.attributes, profile.reload.attributes, event.reload.attributes, reservation.reload.attributes
          ]
        }
      end
    end
  end

  describe "GET /support" do
    context "as staff without the admin role" do
      it "shows the exact journey report guidance in the overview [EMA-25 AC5]" do
        sign_in_staff_without_admin_role

        get "/support"

        expect(response).to have_http_status(:ok)
        overview = document.at_css("#overview")
        expect(overview).to be_present
        expect(text_of(overview)).to include(
          "Journey reports at /admin/journey_reports show mail activity across accounts."
        )
      end
    end

    context "as a non-staff member" do
      it "omits journey report guidance from the overview [EMA-25 AC5]" do
        user = users(:regular_user)
        user.update!(role: :user, staff: false)
        sign_in_as(user)

        get "/support"

        expect(response).to have_http_status(:ok)
        overview = document.at_css("#overview")
        expect(overview).to be_present
        expect(text_of(overview)).not_to include(
          "Journey reports at /admin/journey_reports show mail activity across accounts."
        )
      end
    end

    context "as an admin-role user without staff status" do
      it "omits journey report guidance from the overview [EMA-25 AC5]" do
        user = users(:admin_user)
        user.update!(role: :admin, staff: false)
        sign_in_as(user)

        get "/support"

        expect(response).to have_http_status(:ok)
        overview = document.at_css("#overview")
        expect(overview).to be_present
        expect(text_of(overview)).not_to include(
          "Journey reports at /admin/journey_reports show mail activity across accounts."
        )
      end
    end
  end
end
