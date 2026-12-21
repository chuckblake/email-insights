require "rails_helper"

# Independently derived from EMA-28 and the accepted plan's public interfaces.
# Reuses AuthenticationHelpers and the account/user fixtures through rails_helper.
# No shared journey fixture is supplied; records use the declared setup interfaces.
# Ambiguities: none. No-mail rows use the accepted interface's single time cell.
RSpec.describe "EMA-28 tracking addresses for an admin journey report", type: :request do
  fixtures :accounts, :users

  let(:now) { Time.utc(2026, 12, 21, 0, 30, 5) }
  let(:staff) { users(:regular_user) }
  let(:report) { create_report(brand: "Acceptance Atelier") }
  let(:address) { "ema28private73@tracking.example.test" }
  let(:explanation) do
    "The full address is shown one time, when it is issued. Only its fingerprint is kept."
  end
  let(:support_guidance) do
    "Select a tracking label on a report to see its event history."
  end

  around do |example|
    # A non-UTC application zone makes local-date and local-time output observable.
    Time.use_zone("Pacific/Honolulu") do
      travel_to(now) { example.run }
    end
  end

  def create_report(brand:, account: accounts(:other_account), status: :collecting)
    @acceptance_report_number = (@acceptance_report_number || 0) + 1
    account.journey_reports.create!(
      brand: brand,
      slug: "ema-28-acceptance-#{@acceptance_report_number}",
      week_of: Date.new(2140, 1, 1).beginning_of_week(:monday) + @acceptance_report_number.weeks,
      status: status
    )
  end

  def create_profile(report, label:, address:, created_at: Time.current - 1.day)
    report.profiles.create!(
      label: label,
      address_digest: JourneyProfile.digest(address),
      created_at: created_at
    )
  end

  def create_event(profile, kind:, occurred_at: Time.current - 1.hour)
    attributes = { kind: kind, subject: "Synthetic #{kind} event", occurred_at: occurred_at }
    attributes[:delivery_digest] = SecureRandom.hex(32) if kind == :email
    profile.events.create!(attributes)
  end

  def document
    Nokogiri::HTML5(response.body)
  end

  def row_for(profile)
    row = document.css(".admin-table__row").find do |candidate|
      candidate.at_css("a[href='#{admin_journey_profile_events_path(profile)}']")
    end
    expect(row).not_to be_nil
    row
  end

  def cell_texts(row)
    row.css(".admin-table__cell").map { |cell| cell.text.squish }
  end

  def expect_no_address_disclosure(profile, full_address)
    [profile.address_digest, full_address, full_address.split("@").first].each do |private_value|
      expect(response.body).not_to include(private_value)
      expect(document.text).not_to include(private_value)
    end
  end

  shared_examples "a refused report request" do
    it "redirects without disclosing report or profile data", source_criterion: "EMA-28 AC5" do
      profile = create_profile(report, label: "Confidential signup", address: address)

      get admin_journey_report_path(report)

      expect(response).to have_http_status(:found)
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq("Not authorized.")
      expect(response.body).not_to include(report.brand, profile.label, profile.address_digest.first(8))
      expect(document.css(".admin-table__row")).to be_empty
      expect_no_address_disclosure(profile, address)
    end
  end

  describe "GET /admin/journey_reports/:id" do
    context "as staff without the admin role" do
      before do
        staff.update!(role: :user, staff: true)
        sign_in_as(staff)
      end

      it "shows ordered, scoped profiles, the twelve headers, links and fingerprints", source_criterion: "EMA-28 AC1" do
        requested = create_report(brand: "Withdrawn Atelier", status: :withdrawn)
        other_report = create_report(brand: "Unrequested Atelier", account: accounts(:default_account))
        first_address = "ema28first91@tracking.example.test"
        second_address = "ema28second82@tracking.example.test"
        outside_address = "ema28outside64@tracking.example.test"
        first = create_profile(
          requested, label: "Zulu signup", address: first_address,
          created_at: Time.new(2026, 12, 16, 0, 15, 0, "+02:00")
        )
        second = create_profile(
          requested, label: "Alpha signup", address: second_address,
          created_at: Time.new(2026, 12, 14, 23, 30, 0, "-07:00")
        )
        outside = create_profile(other_report, label: "Unrequested signup", address: outside_address)
        create_event(first, kind: :email)
        create_event(second, kind: :email)
        create_event(outside, kind: :email)

        get admin_journey_report_path(requested)

        expect(response).to have_http_status(:ok)
        expect(document.at_css("h1").text.squish).to eq(requested.brand)
        expect(document.css(".admin-table__header-cell").map { |cell| cell.text.squish }).to eq(
          ["Label", "Fingerprint", "Issued", "Emails received", "First email", "Newest email",
           "Registration", "Browse", "Cart", "Click", "Website", "Gap"]
        )
        rows = document.css(".admin-table__row")
        expect(rows.map { |row| cell_texts(row).first }).to eq([first.label, second.label])
        expect(cell_texts(rows[0])[0, 3]).to eq([first.label, first.address_digest.first(8), "2026-12-15"])
        expect(cell_texts(rows[1])[0, 3]).to eq([second.label, second.address_digest.first(8), "2026-12-15"])
        [first, second].zip(rows).each do |profile, row|
          links = row.css(".admin-table__cell").first.css("a")
          expect(links.length).to eq(1)
          expect(links.first.text.squish).to eq(profile.label)
          expect(links.first["href"]).to eq(admin_journey_profile_events_path(profile))
          expect(links.first["data-turbo-method"]).to be_nil
          expect(row.css("form")).to be_empty
        end
        expect(document.text.squish.scan(explanation).length).to eq(1)
        expect(response.body).not_to include(other_report.brand, outside.label, outside.address_digest.first(8))
        [[first, first_address], [second, second_address], [outside, outside_address]].each do |profile, full_address|
          expect_no_address_disclosure(profile, full_address)
        end
      end

      [:default_account, :other_account].product([:collecting, :withdrawn]).each do |account_name, status|
        it "allows the #{status} report in #{account_name}", source_criterion: "EMA-28 AC1, AC5" do
          requested = create_report(brand: "Accessible Atelier", account: accounts(account_name), status: status)
          profile = create_profile(requested, label: "Accessible signup", address: address)

          get admin_journey_report_path(requested)

          expect(response).to have_http_status(:ok)
          expect(document.at_css("h1").text.squish).to eq(requested.brand)
          expect(document.css(".admin-table__row").length).to eq(1)
          expect(cell_texts(row_for(profile)).first).to eq(profile.label)
        end
      end

      it "returns an empty report without profile rows", source_criterion: "EMA-28 AC1" do
        get admin_journey_report_path(report)

        expect(response).to have_http_status(:ok)
        expect(document.at_css("h1").text.squish).to eq(report.brand)
        expect(document.css(".admin-table__row")).to be_empty
        expect(document.text.squish.scan(explanation).length).to eq(1)
      end

      it "counts each stored kind and uses email receipt extrema rather than insertion order", source_criterion: "EMA-28 AC2" do
        profile = create_profile(report, label: "Several receipts", address: address, created_at: now - 10.days)
        create_event(profile, kind: :email, occurred_at: Time.new(2026, 12, 19, 1, 25, 8, "+05:30"))
        create_event(profile, kind: :email, occurred_at: Time.new(2026, 12, 16, 23, 15, 2, "-07:00"))
        create_event(profile, kind: :email, occurred_at: Time.utc(2026, 12, 18, 12))
        { registration: 1, browse: 2, cart: 3, click: 4, website: 5, gap: 6 }.each do |kind, count|
          count.times do |index|
            create_event(profile, kind: kind, occurred_at: index.even? ? now - 30.days : now - 1.minute)
          end
        end
        sibling = create_profile(report, label: "Sibling receipts", address: "ema28sibling56@tracking.example.test")
        2.times { create_event(sibling, kind: :email) }
        2.times { create_event(sibling, kind: :registration) }

        get admin_journey_report_path(report)

        expect(response).to have_http_status(:ok)
        row = row_for(profile)
        expect(cell_texts(row)).to eq(
          [profile.label, profile.address_digest.first(8), "2026-12-11", "3",
           "2026-12-17T06:15:02Z", "2026-12-18T19:55:08Z", "1", "2", "3", "4", "5", "6"]
        )
        expect(cell_texts(row_for(sibling)).drop(3)).to eq(
          ["2", "2026-12-20T23:30:05Z", "2026-12-20T23:30:05Z", "2", "0", "0", "0", "0", "0"]
        )
        expect(row.text).not_to include("No email yet", "nothing received")
        expect(row.css(".tabler-alert-triangle-outline")).to be_empty
      end

      it "uses one email for both times and keeps every observation count at zero", source_criterion: "EMA-28 AC2, AC3, AC4" do
        profile = create_profile(report, label: "One receipt", address: address, created_at: now - 10.days)
        create_event(profile, kind: :email, occurred_at: Time.new(2026, 12, 19, 23, 30, 5, "-07:00"))

        get admin_journey_report_path(report)

        expect(response).to have_http_status(:ok)
        row = row_for(profile)
        expect(cell_texts(row)).to eq(
          [profile.label, profile.address_digest.first(8), "2026-12-11", "1",
           "2026-12-20T06:30:05Z", "2026-12-20T06:30:05Z", "0", "0", "0", "0", "0", "0"]
        )
        expect(row.text).not_to include("No email yet", "nothing received")
        expect(row.css(".tabler-alert-triangle-outline")).to be_empty
      end

      it "keeps a profile with only observations at zero emails and one no-mail message", source_criterion: "EMA-28 AC2, AC3, AC4" do
        profile = create_profile(report, label: "Activity only", address: address, created_at: now - 73.hours)
        create_event(profile, kind: :registration)
        2.times { create_event(profile, kind: :browse) }
        create_event(profile, kind: :gap)
        sibling = create_profile(report, label: "Mail elsewhere", address: "ema28elsewhere47@tracking.example.test")
        create_event(sibling, kind: :email)

        get admin_journey_report_path(report)

        expect(response).to have_http_status(:ok)
        row = row_for(profile)
        cells = cell_texts(row)
        expect(cells.length).to eq(11)
        expect(cells[3]).to eq("0")
        expect(cells[4]).to start_with("No email yet")
        expect(row.text.scan("No email yet").length).to eq(1)
        expect(cells.drop(5)).to eq(["1", "2", "0", "0", "0", "1"])
        expect(row.css(".tabler-alert-triangle-outline").length).to eq(1)
      end

      [
        [0, nil],
        [72.hours - 1.second, nil],
        [72.hours, nil],
        [72.hours + 1.second, 3],
        [73.hours, 3],
        [96.hours - 1.second, 3],
        [96.hours, 4]
      ].each do |age, expected_days|
        it "applies the strict warning boundary at #{age.to_i} seconds", source_criterion: "EMA-28 AC3, AC4" do
          profile = create_profile(report, label: "Awaiting receipt", address: address, created_at: now - age)

          get admin_journey_report_path(report)

          expect(response).to have_http_status(:ok)
          row = row_for(profile)
          cells = cell_texts(row)
          expect(cells.length).to eq(11)
          expect(cells[3]).to eq("0")
          expect(cells[4]).to start_with("No email yet")
          expect(row.text.scan("No email yet").length).to eq(1)
          expect(cells.drop(5)).to eq(["0", "0", "0", "0", "0", "0"])
          icons = row.css(".tabler-alert-triangle-outline")
          if expected_days
            warning = "Issued #{expected_days} days ago, nothing received"
            expect(icons.length).to eq(1)
            expect(icons.first.parent.text.squish).to eq(warning)
            expect(row.text.squish.scan(warning).length).to eq(1)
          else
            expect(icons).to be_empty
            expect(row.text).not_to include("nothing received")
          end
        end
      end

      it "returns 404 for an unknown report", source_criterion: "EMA-28 AC5" do
        profile = create_profile(report, label: "Existing private signup", address: address)

        get admin_journey_report_path(JourneyReport.maximum(:id).to_i + 1)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(report.brand, profile.label, profile.address_digest.first(8))
        expect_no_address_disclosure(profile, address)
      end

      it "keeps repeated visits read-only and exposes no journey mutation controls", source_criterion: "EMA-28 constraints: GET only" do
        profile = create_profile(report, label: "Read only signup", address: address)
        create_event(profile, kind: :email)
        path = admin_journey_report_path(report)

        expect do
          2.times do
            get path
            expect(response).to have_http_status(:ok)
          end
        end.not_to change {
          [report.reload.attributes, profile.reload.attributes, profile.events.order(:id).map(&:attributes),
           JourneyReport.count, JourneyProfile.count, JourneyEvent.count]
        }
        expect(document.css("form[action*='/journey'], a[href*='/journey'][data-turbo-method]")).to be_empty
        [:post, :put, :patch, :delete].each do |verb|
          expect do
            Rails.application.routes.recognize_path(path, method: verb)
          end.to raise_error(ActionController::RoutingError)
        end
      end
    end

    context "as a guest" do
      include_examples "a refused report request"
    end

    context "as a non-staff member" do
      before { sign_in_as(users(:regular_user)) }

      include_examples "a refused report request"
    end

    context "as an admin-role user without staff status" do
      before do
        user = users(:admin_user)
        user.update!(staff: false)
        sign_in_as(user)
      end

      include_examples "a refused report request"
    end
  end

  describe "GET /support" do
    context "as staff" do
      before do
        staff.update!(role: :user, staff: true)
        sign_in_as(staff)
      end

      it "explains label navigation in the overview", source_criterion: "EMA-28 observable contract: Support" do
        get "/support"

        expect(response).to have_http_status(:ok)
        expect(document.at_css("#overview").text.squish).to include(support_guidance)
      end
    end

    context "as a non-staff member" do
      before { sign_in_as(users(:regular_user)) }

      it "keeps the label navigation guidance staff-only", source_criterion: "EMA-28 observable contract: Support" do
        get "/support"

        expect(response).to have_http_status(:ok)
        expect(document.at_css("#overview").text.squish).not_to include(support_guidance)
        expect(document.text.squish).not_to include(support_guidance)
      end
    end
  end
end
