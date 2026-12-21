# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin journey reports", type: :request do
  fixtures :accounts, :users

  around do |example|
    travel_to(Time.utc(2026, 12, 20, 18)) { example.run }
  end

  def sign_in_staff
    users(:regular_user).update!(role: :user, staff: true)
    sign_in_as(users(:regular_user))
  end

  def create_report(brand, account: accounts(:default_account), status: :collecting, created_at: Time.current)
    @report_number = @report_number.to_i + 1
    account.journey_reports.create!(brand:, status:, created_at:, slug: "admin-report-#{@report_number}",
      week_of: Date.new(2035, 1, 1) + @report_number.weeks)
  end

  def create_profile(report, label: "Newsletter", address: "#{report.slug}-#{label}@inbox.example")
    report.profiles.create!(label:, address_digest: JourneyProfile.digest(address))
  end

  def create_event(profile, occurred_at, kind: :email)
    @event_number = @event_number.to_i + 1
    digest = Digest::SHA256.hexdigest("admin-delivery-#{@event_number}") if kind == :email
    profile.events.create!(kind:, occurred_at:, subject: "Private subject", delivery_digest: digest)
  end

  def expect_denied
    report = create_report("Private brand")
    get admin_journey_reports_path

    expect(response).to have_http_status(:found)
    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq("Not authorized.")
    expect(response.body).not_to include(report.brand)
    expect(Nokogiri::HTML5(response.body).css(".admin-table__row")).to be_empty
  end

  describe "GET /admin/journey_reports" do
    context "as a guest" do
      it "redirects without disclosing report data" do
        expect_denied
      end
    end

    context "as a non-staff member" do
      it "redirects without disclosing report data" do
        sign_in_as(users(:regular_user))
        expect_denied
      end
    end

    context "as an admin without staff status" do
      it "redirects without disclosing report data" do
        users(:admin_user).update!(staff: false)
        sign_in_as(users(:admin_user))
        expect_denied
      end
    end

    context "as staff without the admin role" do
      before { sign_in_staff }

      let(:frame_selector) { "turbo-frame#admin_journey_reports_table" }

      def report_page(path = admin_journey_reports_path)
        get path
        expect(response).to have_http_status(:ok)
        page = Nokogiri::HTML5(response.body)
        expect(page.at_css(frame_selector)).to be_present
        page
      end

      def rows(page)
        page.css("#{frame_selector} .admin-table__row").map do |row|
          row.css(".admin-table__cell").map { |cell| cell.text.squish }
        end
      end

      def totals(page)
        page.css(".admin-stat-card").to_h do |card|
          [card.at_css(".admin-stat-card__label").text.squish, card.at_css(".admin-stat-card__value").text.squish]
        end
      end

      it "shows an empty list and zero totals without the fictional sample" do
        page = report_page

        expect(page.at_css("h1").text.squish).to eq("Journey reports")
        expect(rows(page)).to be_empty
        expect(page.at_css(frame_selector).text).not_to include("Summit Supply")
        expect(totals(page)).to eq(
          "Reports" => "0", "Tracking addresses" => "0", "Emails received in the last 7 days" => "0"
        )
      end

      it "shows each stored report once with all-time email activity and UTC dates across accounts" do
        other = accounts(:other_account)
        other.update!(name: "Other <em>Company</em>")
        busy = create_report("Outdoor Co", account: other, status: :withdrawn,
          created_at: Time.new(2026, 12, 18, 23, 30, 0, "-05:00"))
        first = create_profile(busy)
        second = create_profile(busy, label: "Checkout")
        create_event(first, 12.days.ago)
        create_event(first, 168.hours.ago)
        create_event(first, Time.new(2026, 12, 19, 22, 34, 56, "-05:00"))
        create_event(second, 2.days.ago)
        create_event(second, Time.current, kind: :cart)

        empty = create_report("No profiles", created_at: Time.new(2026, 12, 19, 23, 30, 0, "-05:00"))
        silent = create_report("Observations only", created_at: 3.days.ago)
        create_event(create_profile(silent), Time.current, kind: :browse)

        page = report_page

        expect(page.css(".admin-table__header-cell").map { |cell| cell.text.squish }).to eq(
          ["Brand", "Account", "Tracking addresses", "Emails received", "Newest email", "Created"]
        )
        expect(rows(page)).to contain_exactly(
          [busy.brand, other.name, "2", "4", "2026-12-20T03:34:56Z", "2026-12-19"],
          [empty.brand, accounts(:default_account).name, "0", "0", "none", "2026-12-20"],
          [silent.brand, accounts(:default_account).name, "1", "0", "none", "2026-12-17"]
        )
        expect(page.css(".admin-table__cell em")).to be_empty
      end

      it "counts each email at the seven-day boundary even outside the published edition" do
        report = create_report("Published brand", created_at: 10.days.ago)
        profile = create_profile(report)
        original = create_event(profile, 168.hours.ago - 1.second)
        report.update!(status: :published, published_at: 168.hours.ago, edition: { "event_ids" => [original.id] })
        2.times { create_event(profile, 168.hours.ago) }

        page = report_page

        expect(totals(page)["Emails received in the last 7 days"]).to eq("2")
        expect(rows(page)).to eq([
          [report.brand, report.account.name, "1", "3", "2026-12-13T18:00:00Z", "2026-12-10"]
        ])
      end

      it "pages by activity and counts emails across both pages from exactly 168 hours ago through now" do
        on_page = Array.new(20) do |index|
          create_report("Brand #{index}", created_at: 1.day.ago + (index / 2).minutes)
        end
        create_event(create_profile(on_page[0]), Time.current)
        create_event(create_profile(on_page[1]), 1.second.from_now)
        off_page = create_report("Withdrawn brand", account: accounts(:other_account), status: :withdrawn,
          created_at: 20.days.ago)
        first = create_profile(off_page)
        second = create_profile(off_page, label: "Checkout")
        create_event(first, 168.hours.ago)
        create_event(first, 168.hours.ago - 1.second)
        create_event(second, 6.days.ago)
        create_event(second, 10.days.ago)
        %i[registration browse cart click website gap].each do |kind|
          create_event(first, Time.current, kind:)
        end
        JourneyAddressReservation.create!(address_digest: JourneyProfile.digest("retired@inbox.example"))
        expected_totals = {
          "Reports" => "21", "Tracking addresses" => "4", "Emails received in the last 7 days" => "3"
        }

        page_one = report_page

        expect(totals(page_one)).to eq(expected_totals)
        expect(rows(page_one).map(&:first)).to eq(([on_page[1], on_page[0]] + on_page.drop(2).reverse).map(&:brand))
        frame = page_one.at_css(frame_selector)
        expect(frame.text.squish).to match(/\b1\s*[-–]\s*20 of 21\b/)
        link = frame.at_css('nav[aria-label="Pagination"] a[href$="?page=2"]')
        expect(link).to be_present
        expect(link["data-turbo-action"]).to eq("advance")

        page_two = report_page(link["href"])

        expect(totals(page_two)).to eq(expected_totals)
        expect(rows(page_two)).to eq([
          [off_page.brand, accounts(:other_account).name, "2", "4", "2026-12-14T18:00:00Z", "2026-11-30"]
        ])
        expect(page_two.at_css(frame_selector).text.squish).to match(/\b21\s*[-–]\s*21 of 21\b/)
      end

      it "uses creation time only without email and breaks activity ties by descending report ID" do
        recent = create_report("Recent mail", created_at: 10.days.ago)
        profile = create_profile(recent)
        create_event(profile, 9.days.ago)
        create_event(profile, 1.day.ago)
        create_event(profile, Time.current, kind: :click)
        newest = create_report("Recent empty", created_at: 12.hours.ago)

        low = create_report("Tied mail low", created_at: 7.days.ago)
        create_event(create_profile(low), 2.days.ago)
        middle = create_report("Tied observation", created_at: 2.days.ago)
        create_event(create_profile(middle), Time.current, kind: :website)
        high = create_report("Tied mail high", created_at: 8.days.ago)
        create_event(create_profile(high), 2.days.ago)
        empty_low = create_report("Tied empty low", created_at: 3.days.ago)
        empty_high = create_report("Tied empty high", created_at: 3.days.ago)
        oldest = create_report("New report with older mail", created_at: 1.hour.ago)
        create_event(create_profile(oldest), 6.days.ago)

        expect(rows(report_page).map(&:first)).to eq(
          [newest, recent, high, middle, low, empty_high, empty_low, oldest].map(&:brand)
        )
      end

      it "repeats reads without changing records or exposing write controls, addresses or digests" do
        report = create_report("Read only")
        address = "maple-lantern@inbox.example"
        profile = create_profile(report, address:)
        event = create_event(profile, 1.hour.ago)
        reservation = JourneyAddressReservation.create!(address_digest: JourneyProfile.digest("retired@inbox.example"))

        expect do
          2.times do
            page = report_page
            page.css("#{frame_selector}, .admin-stat-card").each do |section|
              expect(section.css("form, button, input, [data-turbo-method], [data-method]:not([data-method='get'])")).to be_empty
            end
            expect(response.body).not_to include(address, "maple-lantern", profile.address_digest,
              reservation.address_digest, event.delivery_digest, event.subject)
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

  describe "write requests to /admin/journey_reports" do
    it "does not route mutations" do
      %i[post put patch delete].each do |method|
        expect { Rails.application.routes.recognize_path(admin_journey_reports_path, method:) }
          .to raise_error(ActionController::RoutingError)
      end
    end
  end

  describe "GET /support" do
    let(:guidance) { "Journey reports at /admin/journey_reports show mail activity across accounts." }

    def overview
      get support_path
      expect(response).to have_http_status(:ok)
      section = Nokogiri::HTML5(response.body).at_css("#overview")
      expect(section).to be_present
      section.text.squish
    end

    context "as staff without the admin role" do
      it "explains and links to the report list" do
        sign_in_staff
        expect(overview).to include(guidance)
        assert_select "#overview a[href=?]", admin_journey_reports_path, text: admin_journey_reports_path
      end
    end

    context "as a non-staff member" do
      it "omits the report guidance" do
        sign_in_as(users(:regular_user))
        expect(overview).not_to include(guidance)
        assert_select "#overview a[href=?]", admin_journey_reports_path, count: 0
      end
    end

    context "as an admin without staff status" do
      it "omits the report guidance" do
        users(:admin_user).update!(staff: false)
        sign_in_as(users(:admin_user))
        expect(overview).not_to include(guidance)
        assert_select "#overview a[href=?]", admin_journey_reports_path, count: 0
      end
    end
  end
end
