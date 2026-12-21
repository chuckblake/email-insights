# frozen_string_literal: true

require "system_helper"

RSpec.describe "Admin journeys", type: :system do
  fixtures :accounts, :users

  let(:report_frame) { "turbo-frame#admin_journey_reports_table" }

  def create_email(report, label:, subject:, body:)
    profile = report.profiles.create!(label:, address_digest: JourneyProfile.digest("#{label}@inbox.example"))
    profile.events.create!(kind: :email, subject:, body:, occurred_at: report.created_at + 1.hour,
      delivery_digest: Digest::SHA256.hexdigest("journey-delivery-#{profile.id}"))
  end

  def open_brand_on_page_two(report, first_page_report)
    expect(page).to have_current_path(admin_journey_reports_path(page: 2))
    within(report_frame) do
      expect(page).to have_link(report.brand, href: admin_journey_report_path(report), exact: true)
      expect(page).to have_no_link(first_page_report.brand, exact: true)
      expect(page).to have_no_text("Content missing")
      click_link report.brand, exact: true
    end

    expect(page).to have_current_path(admin_journey_report_path(report))
    expect(page).to have_css("h1", exact_text: report.brand)
    expect(page).to have_css("nav[aria-label='Primary navigation']")
    expect(page).to have_no_css(report_frame)
    expect(page).to have_no_text("Content missing")
  end

  it "returns to page two with Back and follows the selected brand and tracking label to its email" do
    reports = Array.new(21) do |index|
      accounts(:other_account).journey_reports.create!(
        brand: "Brand #{index}", status: :collecting, slug: "journey-navigation-#{index}",
        week_of: Date.new(2035, 1, 1) + index.weeks, created_at: Time.utc(2026, 1, 1) + index.days
      )
    end
    report = reports.first
    other = create_email(report, label: "Checkout", subject: "Your receipt", body: "Your order is confirmed.")
    email = create_email(report, label: "Newsletter", subject: "Welcome", body: "Thanks for subscribing.")
    profile = email.journey_profile

    staff = users(:regular_user)
    staff.update!(role: :user, staff: true)
    sign_in_as(staff, path: admin_root_path)
    within("nav[aria-label='Primary navigation']") { click_link "Journeys", exact: true }

    expect(page).to have_current_path(admin_journey_reports_path)
    expect(page).to have_css(report_frame)
    expect(page).to have_link(reports.last.brand, exact: true)
    expect(page).to have_no_text("Content missing")
    within("#{report_frame} nav[aria-label='Pagination']") { click_link "2", exact: true }

    expect(page).to have_css("#{report_frame}[src$='?page=2']")
    open_brand_on_page_two(report, reports.last)
    page.go_back
    open_brand_on_page_two(report, reports.last)

    click_link profile.label, href: admin_journey_profile_events_path(profile), exact: true
    expect(page).to have_current_path(admin_journey_profile_events_path(profile))
    expect(page).to have_css("h1", exact_text: profile.label)
    expect(page).to have_no_link(other.subject, exact: true)
    expect(page).to have_no_text("Content missing")

    click_link email.subject, href: admin_journey_profile_event_path(profile, email), exact: true
    expect(page).to have_current_path(admin_journey_profile_event_path(profile, email))
    expect(page).to have_css("h1", exact_text: email.subject)
    expect(page).to have_css("#journey-event-body", exact_text: email.body)
    expect(page).to have_no_text(other.body)
    expect(page).to have_no_text("Content missing")
  end
end
