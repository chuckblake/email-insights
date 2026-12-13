# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin beta signups", type: :request do
  fixtures :accounts, :users

  def rows
    Nokogiri::HTML5(response.body).css(".admin-table__row").map do |row|
      row.css(".admin-table__cell").map { |cell| cell.text.squish }
    end
  end

  def expect_denied
    lead = BetaSignup.capture("private@example.test")
    get admin_beta_signups_path

    expect(response).to have_http_status(:found)
    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq("Not authorized.")
    expect(response.body).not_to include(lead.email)
  end

  describe "GET /admin/beta_signups" do
    context "as a staff member without the admin role" do
      before do
        users(:regular_user).update!(role: :user, staff: true)
        sign_in_as(users(:regular_user))
      end

      it "links from support and displays the empty state" do
        get support_path
        assert_select "#overview a[href=?]", admin_beta_signups_path, text: "Beta signups"
        get admin_beta_signups_path
        expect(response).to have_http_status(:ok)
        assert_select "h1", text: "Beta signups"
        assert_select ".admin-table__empty", text: /No beta signups/
      end

      it "lists complete and partial responses newest first and breaks ties by descending id" do
        date = Time.utc(2026, 12, 13, 17)
        first, second, third = freeze_time do
          %w[first second third].map { |name| BetaSignup.capture("#{name}@example.test") }
        end
        third.update!(created_at: date - 1.day)
        first.update!(created_at: date)
        second.update!(created_at: date)
        answers = { role_key: "agency", workaround_keys: %w[manual], product_key: "journey_research",
          monthly_time_key: "hours_4_8", frustration: "   " }
        first.submit_survey(answers)
        first.save_conversation(false)
        second.submit_survey(answers.merge(role_key: "other", role_other: "<b>Creator</b>", product_key: "other",
          product_other: "<b>Reports</b>", frustration: "<script>alert(1)</script>"))
        second.save_conversation(true)
        saved = second.reload.attributes

        get admin_beta_signups_path

        expect(response).to have_http_status(:ok)
        headers = Nokogiri::HTML5(response.body).css(".admin-table__header-cell").map { |h| h.text.squish }
        expect(headers).to eq(["Email", "Date", "Role", "Monthly time", "Most valuable feature", "Frustration", "Conversation"])
        catalog = BetaSignup.survey_options
        expect(rows).to eq([
          [second.email, date.iso8601, "Other — please specify. <b>Creator</b>", "4–8 hours",
            "Something else — please specify. <b>Reports</b>", "<script>alert(1)</script>", "Yes"],
          [first.email, date.iso8601, catalog[:role_key]["agency"], "4–8 hours",
            catalog[:product_key]["journey_research"], "—", "No"],
          [third.email, (date - 1.day).iso8601, "—", "—", "—", "—", "Not answered"]
        ])
        expect(response.body).not_to include("<script>alert(1)</script>")
        expect(response.body).not_to include(second.token)
        expect(second.reload.attributes).to eq(saved)
      end
    end

    it "redirects a guest" do
      expect_denied
    end

    it "hides the support link and redirects a non-staff member" do
      sign_in_as(users(:regular_user))
      get support_path
      assert_select "a[href=?]", admin_beta_signups_path, count: 0
      expect_denied
    end

    it "denies an admin role without staff status" do
      users(:regular_user).update!(role: :admin, staff: false)
      sign_in_as(users(:regular_user))
      expect_denied
    end
  end
end
