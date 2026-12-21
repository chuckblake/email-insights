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

  def create_profile(report, label: "Newsletter", address: "#{report.slug}-#{label}@inbox.example", created_at: Time.current)
    report.profiles.create!(label:, address_digest: JourneyProfile.digest(address), created_at:)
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

  let(:journeys_selector) do
    "nav[aria-label='Primary navigation'] a.admin-sidebar__nav-link[href='#{admin_journey_reports_path}']"
  end

  describe "GET /admin" do
    context "as staff without the admin role" do
      it "links to the report list from Journeys in the primary sidebar" do
        sign_in_staff
        get admin_root_path

        expect(response).to have_http_status(:ok)
        links = Nokogiri::HTML5(response.body).css(journeys_selector)
        expect(links.size).to eq(1)
        link = links.first
        expect(link.css(".tabler-mail-outline.admin-sidebar__nav-icon").size).to eq(1)
        labels = link.css(".admin-sidebar__nav-label[data-sidebar-target='label']")
        expect(labels.map { |label| label.text.squish }).to eq(["Journeys"])
        expect(link["class"].split).not_to include("active")
        expect(link["data-turbo-method"]).to be_nil
        expect(link["target"]).to be_nil

        get link["href"]
        expect(response).to have_http_status(:ok)
        assert_select "turbo-frame#admin_journey_reports_table"
      end
    end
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

      def report_page(path = admin_journey_reports_path, headers: {})
        get path, headers: headers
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

      def expect_brand_links(page, reports)
        report_rows = page.css("#{frame_selector} .admin-table__row")
        expect(report_rows.size).to eq(reports.size)
        report_rows.zip(reports).each do |row, report|
          cell = row.at_css(".admin-table__cell")
          expect(cell.text.squish).to eq(report.brand)
          links = cell.css("a")
          expect(links.size).to eq(1)
          link = links.first
          expect(link.text.squish).to eq(report.brand)
          expect(link["href"]).to eq(admin_journey_report_path(report))
          expect(link["data-turbo-frame"]).to eq("_top")
          expect(link["data-turbo-method"]).to be_nil
          expect(link["target"]).to be_nil
        end
      end

      it "keeps Journeys active on the list, report, event history and received email" do
        report = create_report("Outdoor Co")
        profile = create_profile(report)
        email = create_event(profile, 1.hour.ago)
        paths = [
          admin_journey_reports_path, admin_journey_report_path(report),
          admin_journey_profile_events_path(profile), admin_journey_profile_event_path(profile, email)
        ]

        paths.each do |path|
          get path
          expect(response).to have_http_status(:ok)
          links = Nokogiri::HTML5(response.body).css("#{journeys_selector}.active")
          expect(links.map { |link| link.text.squish }).to eq(["Journeys"])
        end
      end

      it "links each escaped brand to its own full-page report on both pages" do
        recent = Array.new(20) { |index| create_report("Brand #{index}", created_at: index.minutes.ago) }
        oldest = create_report("Other & Co", created_at: 1.day.ago)

        page_one = report_page
        expect_brand_links(page_one, recent)
        pagination = page_one.at_css(frame_selector).at_css('nav[aria-label="Pagination"]')
        page_link = pagination.css("a").find { |link| link.text.squish == "2" }
        expect(page_link).to be_present
        expect(page_link["href"]).to eq(admin_journey_reports_path(page: 2))
        expect(page_link["data-turbo-action"]).to eq("advance")

        page_two = report_page(page_link["href"], headers: { "Turbo-Frame" => "admin_journey_reports_table" })
        expect_brand_links(page_two, [oldest])
        expect(response.body).to include("Other &amp; Co")

        get page_two.at_css("#{frame_selector} .admin-table__row a")["href"]
        expect(response).to have_http_status(:ok)
        expect(Nokogiri::HTML5(response.body).at_css("h1").text.squish).to eq(oldest.brand)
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

  describe "GET /admin/journey_reports/:id" do
    let(:report) { create_report("Private brand", account: accounts(:other_account)) }
    let(:address) { "maple-lantern@inbox.example" }
    let(:explanation) { "The full address is shown one time, when it is issued. Only its fingerprint is kept." }

    around do |example|
      Time.use_zone("Pacific/Honolulu") { example.run }
    end

    def expect_private_address(page, profile, address)
      [response.body, page.text].each do |output|
        expect(output).not_to include(profile.address_digest, address, address.split("@").first)
      end
    end

    def expect_profile_access_denied
      profile = create_profile(report, label: "Private signup", address:)

      get admin_journey_report_path(report)

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq("Not authorized.")
      expect(response.body).not_to include(report.brand, profile.label, profile.address_digest.first(8))
      page = Nokogiri::HTML5(response.body)
      expect(page.css(".admin-table__row")).to be_empty
      expect_private_address(page, profile, address)
    end

    context "as a guest" do
      it "redirects without disclosing profile data" do
        expect_profile_access_denied
      end
    end

    context "as a non-staff member" do
      it "redirects without disclosing profile data" do
        sign_in_as(users(:regular_user))
        expect_profile_access_denied
      end
    end

    context "as an admin without staff status" do
      it "redirects without disclosing profile data" do
        users(:admin_user).update!(staff: false)
        sign_in_as(users(:admin_user))
        expect_profile_access_denied
      end
    end

    context "as staff without the admin role" do
      before { sign_in_staff }

      def tracking_page(target = report)
        get admin_journey_report_path(target)
        expect(response).to have_http_status(:ok)
        page = Nokogiri::HTML5(response.body)
        expect(page.at_css("h1").text.squish).to eq(target.brand)
        page
      end

      def cells(row)
        row.css(".admin-table__cell").map { |cell| cell.text.squish }
      end

      def row_for(page, profile)
        link = page.at_css(".admin-table__row a[href='#{admin_journey_profile_events_path(profile)}']")
        expect(link).to be_present
        link.ancestors(".admin-table__row").first
      end

      def expect_no_mail(row, observations:, days: nil)
        values = cells(row)
        expect(values.size).to eq(11)
        expect(values[3]).to eq("0")
        expect(values[4]).to start_with("No email yet")
        expect(row.css(".admin-table__cell")[4]["class"].split).to include("col-span-2")
        expect(row.text.scan("No email yet").size).to eq(1)
        expect(values.drop(5)).to eq(observations)

        icons = row.css(".tabler-alert-triangle-outline")
        if days
          warning = "Issued #{days} days ago, nothing received"
          expect(icons.size).to eq(1)
          expect(icons.first.parent.text.squish).to eq(warning)
          expect(row.text.squish.scan(warning).size).to eq(1)
        else
          expect(icons).to be_empty
          expect(row.text).not_to include("nothing received")
        end
      end

      %i[default_account other_account].product(%i[collecting withdrawn]).each do |account, status|
        it "opens a #{status} report in #{account}" do
          target = create_report("Accessible brand", account: accounts(account), status:)
          profile = create_profile(target)

          page = tracking_page(target)

          expect(page.css(".admin-table__row").size).to eq(1)
          expect(cells(row_for(page, profile)).first).to eq(profile.label)
        end
      end

      it "lists only this report's profiles by ID with UTC issue dates and links to their histories" do
        target = create_report("Withdrawn brand", account: accounts(:other_account), status: :withdrawn)
        first = create_profile(target, label: "Zulu signup", address:,
          created_at: Time.new(2026, 12, 16, 0, 15, 0, "+02:00"))
        second_address = "secondrecipient@inbox.example"
        second = create_profile(target, label: "Alpha signup", address: second_address,
          created_at: Time.new(2026, 12, 14, 23, 30, 0, "-07:00"))
        other = create_report("Unrequested brand")
        outside_address = "outsiderecipient@inbox.example"
        outside = create_profile(other, label: "Unrequested signup", address: outside_address)
        email = create_event(first, 1.day.ago)
        email.update!(body: "Private message text")
        create_event(second, 1.day.ago)
        create_event(outside, 1.day.ago)

        page = tracking_page(target)

        expect(page.css(".admin-table__header-cell").map { |cell| cell.text.squish }).to eq(
          ["Label", "Fingerprint", "Issued", "Emails received", "First email", "Newest email",
           "Registration", "Browse", "Cart", "Click", "Website", "Gap"]
        )
        rows = page.css(".admin-table__row")
        expect(rows.map { |row| cells(row).first(3) }).to eq([
          [first.label, first.address_digest.first(8), "2026-12-15"],
          [second.label, second.address_digest.first(8), "2026-12-15"]
        ])
        expect(page.text.squish.scan(explanation).size).to eq(1)
        expect(response.body.scan(explanation).size).to eq(1)
        expect(response.body).not_to include(other.brand, outside.label, outside.address_digest.first(8),
          email.delivery_digest, email.subject, email.body)
        expect_private_address(page, first, address)
        expect_private_address(page, second, second_address)
        expect_private_address(page, outside, outside_address)

        [first, second].zip(rows).each do |profile, row|
          links = row.at_css(".admin-table__cell").css("a")
          expect(links.size).to eq(1)
          expect(links.first.text.squish).to eq(profile.label)
          expect(links.first["href"]).to eq(admin_journey_profile_events_path(profile))
          expect(links.first["data-turbo-method"]).to be_nil
          expect(row.css("form")).to be_empty

          get links.first["href"]
          expect(response).to have_http_status(:ok)
          expect(Nokogiri::HTML5(response.body).at_css("h1").text.squish).to eq(profile.label)
        end
      end

      it "shows the explanation and an empty state with no rows when there are no profiles" do
        page = tracking_page

        expect(page.css(".admin-table__row")).to be_empty
        expect(page.at_css(".admin-table__empty").text).to include("No tracking addresses")
        expect(page.text.squish.scan(explanation).size).to eq(1)
      end

      it "counts all stored events per profile and kind and uses only email times, even outside the edition" do
        profile = create_profile(report, created_at: 10.days.ago)
        create_event(profile, Time.iso8601("2026-12-19T01:25:08.456+05:30"))
        create_event(profile, Time.new(2026, 12, 16, 23, 15, 2, "-07:00"))
        selected = create_event(profile, Time.utc(2026, 12, 18, 12))
        { registration: 1, browse: 2, cart: 3, click: 4, website: 5, gap: 6 }.each do |kind, count|
          count.times do |index|
            create_event(profile, index.even? ? 30.days.ago : 1.minute.ago, kind:)
          end
        end
        sibling = create_profile(report, label: "Checkout")
        2.times { create_event(sibling, 1.hour.ago) }
        2.times { create_event(sibling, 1.hour.ago, kind: :registration) }
        report.update!(status: :published, published_at: Time.current, edition: { "event_ids" => [selected.id] })

        page = tracking_page

        row = row_for(page, profile)
        expect(cells(row)).to eq([
          profile.label, profile.address_digest.first(8), "2026-12-10", "3",
          "2026-12-17T06:15:02Z", "2026-12-18T19:55:08Z", "1", "2", "3", "4", "5", "6"
        ])
        expect(cells(row_for(page, sibling)).drop(3)).to eq([
          "2", "2026-12-20T17:00:00Z", "2026-12-20T17:00:00Z", "2", "0", "0", "0", "0", "0"
        ])
        expect(row.text).not_to include("No email yet", "nothing received")
        expect(row.css(".tabler-alert-triangle-outline")).to be_empty
      end

      it "shows a single email in both time columns with zero observations and no warning" do
        profile = create_profile(report, created_at: 10.days.ago)
        create_event(profile, Time.new(2026, 12, 19, 23, 30, 5, "-07:00"))

        row = row_for(tracking_page, profile)

        expect(cells(row)).to eq([
          profile.label, profile.address_digest.first(8), "2026-12-10", "1",
          "2026-12-20T06:30:05Z", "2026-12-20T06:30:05Z", "0", "0", "0", "0", "0", "0"
        ])
        expect(row.text).not_to include("No email yet", "nothing received")
        expect(row.css(".tabler-alert-triangle-outline")).to be_empty
      end

      it "keeps observation counts separate from mail and warns only for the older silent profile" do
        older = create_profile(report, created_at: 73.hours.ago)
        create_event(older, 1.hour.ago, kind: :registration)
        2.times { create_event(older, 1.hour.ago, kind: :browse) }
        create_event(older, 1.hour.ago, kind: :gap)
        younger = create_profile(report, label: "Checkout", created_at: 2.hours.ago)
        create_event(younger, 1.hour.ago, kind: :cart)
        create_event(create_profile(report, label: "With mail"), Time.current)

        page = tracking_page

        expect_no_mail(row_for(page, older), observations: %w[1 2 0 0 0 1], days: 3)
        expect_no_mail(row_for(page, younger), observations: %w[0 0 1 0 0 0])
      end

      [
        [0, nil],
        [72.hours - 1.second, nil],
        [72.hours, nil],
        [72.hours + 1.second, 3],
        [73.hours, 3],
        [96.hours - 1.second, 3],
        [96.hours, 4],
        [10.days, 10]
      ].each do |age, days|
        it "applies the strict 72-hour warning threshold at #{age.to_i} seconds without mail" do
          profile = create_profile(report, created_at: Time.current - age)

          row = row_for(tracking_page, profile)

          expect_no_mail(row, observations: %w[0 0 0 0 0 0], days:)
        end
      end

      it "returns 404 without private data for an unknown report" do
        profile = create_profile(report, label: "Private signup", address:)

        get admin_journey_report_path(JourneyReport.maximum(:id) + 1)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(report.brand, profile.label, profile.address_digest.first(8))
        expect_private_address(Nokogiri::HTML5(response.body), profile, address)
      end

      it "repeats private reads without caching, changing records or exposing write controls" do
        profile = create_profile(report)
        create_event(profile, 1.hour.ago)
        reservation = JourneyAddressReservation.create!(address_digest: JourneyProfile.digest("retired@inbox.example"))

        expect do
          2.times do
            page = tracking_page
            expect(response.headers["Cache-Control"]).to eq("private, no-store")
            expect(page.css('head meta[name="turbo-cache-control"][content="no-cache"]').size).to eq(1)
            expect(page.css("form[action*='/journey'], a[href*='/journey'][data-turbo-method]")).to be_empty
            content = page.at_css("main.admin-content")
            expect(content.css("form, button, input, [data-turbo-method], [data-method]:not([data-method='get'])")).to be_empty
            expect(response.body).not_to include(reservation.address_digest.first(8))
          end
        end.not_to change {
          [
            JourneyReport.count, JourneyProfile.count, JourneyEvent.count, JourneyAddressReservation.count,
            report.reload.attributes, profile.reload.attributes, profile.events.order(:id).map(&:attributes),
            reservation.reload.attributes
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

    it "does not route mutations to an individual report" do
      path = admin_journey_report_path(1)
      expect(path).to eq("/admin/journey_reports/1")
      %i[post put patch delete].each do |method|
        expect { Rails.application.routes.recognize_path(path, method:) }.to raise_error(ActionController::RoutingError)
      end
    end
  end

  describe "GET /support" do
    let(:guidance) { "Journey reports at /admin/journey_reports show mail activity across accounts." }
    let(:brand_guidance) { "In Admin, open Journeys and select a brand to see its tracking addresses." }
    let(:label_guidance) { "Select a tracking label on a report to see its event history." }

    def overview
      get support_path
      expect(response).to have_http_status(:ok)
      section = Nokogiri::HTML5(response.body).at_css("#overview")
      expect(section).to be_present
      section.text.squish
    end

    context "as staff without the admin role" do
      it "links to the report list and explains how to reach a tracking history from the sidebar" do
        sign_in_staff
        expect(overview).to include(guidance, brand_guidance, label_guidance)
        assert_select "#overview a[href=?]", admin_journey_reports_path, text: admin_journey_reports_path
      end
    end

    context "as a non-staff member" do
      it "omits the report guidance" do
        sign_in_as(users(:regular_user))
        expect(overview).not_to include(guidance, brand_guidance, label_guidance)
        expect(Nokogiri::HTML5(response.body).text.squish).not_to include(label_guidance)
        assert_select "#overview a[href=?]", admin_journey_reports_path, count: 0
      end
    end

    context "as an admin without staff status" do
      it "omits the report guidance" do
        users(:admin_user).update!(staff: false)
        sign_in_as(users(:admin_user))
        expect(overview).not_to include(guidance, brand_guidance, label_guidance)
        assert_select "#overview a[href=?]", admin_journey_reports_path, count: 0
      end
    end
  end
end
