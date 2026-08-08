require "system_helper"

RSpec.describe "Admin runs the Monday Experiment", type: :system do
  include ActiveJob::TestHelper
  include WeeklyExperimentPayloads

  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences, :analysis_runs, :experiment_candidates,
    :candidate_evidences, :recommendation_deliveries, :recommendation_decisions,
    :candidate_revisions, :experiment_briefs, :test_outcomes

  let(:profile) { pilot_profiles(:default_profile) }
  let(:admin) { users(:admin_user) }
  let(:client) { instance_double(Ai::Clients::RubyLLM) }

  it "moves permissioned evidence through analysis, qualification, delivery, approval, and reporting" do
    allow(Ai::Client).to receive(:from_prompt).and_return(client)
    allow(client).to receive(:ask) do
      review = profile.account.weekly_reviews.find_by!(week_of: Date.new(2026, 8, 31))
      valid_weekly_experiment_payload(review).to_json
    end

    sign_in_as(admin)
    visit admin_pilot_profile_path(profile)

    click_link "Add evidence"
    select competitor_programs(:alpha).name, from: "Competitor program"
    fill_in "Source url", with: "https://archive.example/system/welcome-3"
    fill_in "Comparison url", with: evidence_items(:welcome_change).source_url
    fill_in "Observation", with: "Alpha added a third educational welcome message."
    select "Customer forward", from: "Collection method"
    click_button "Create Evidence item"
    expect(page).to have_content("Evidence recorded")

    click_link "New weekly review"
    fill_in "Week of", with: "2026-08-31"
    check_evidence("Alpha added a third educational welcome message.")
    check_evidence(evidence_items(:post_purchase_change).observation)
    click_button "Create weekly review"
    expect(page).to have_content("Weekly review created")

    click_button "Run analysis"
    expect(page).to have_content("Analysis enqueued")
    perform_enqueued_jobs(only: WeeklyExperimentAnalysisJob)
    page.refresh
    expect(page).to have_button("Qualify outcome")
    expect(page).to have_content("Teach before the first offer")

    click_button "Qualify outcome"
    expect(page).to have_content("Outcome qualified")

    accept_confirm(/lifecycle@example.com/) { click_button "Send recommendation" }
    expect(page).to have_content("Recommendation queued for lifecycle@example.com")

    select "Approve", from: "Action"
    fill_in "Review seconds", with: "90"
    check "Customer judged this new or meaningfully reframed"
    click_button "Record decision"
    expect(page).to have_content("Decision recorded")
    expect(page).to have_link("Download Markdown brief")

    fill_in "Result", with: "Customer reported a positive directional result."
    fill_in "Notes", with: "Verbatim customer report; no inferred lift."
    click_button "Record result"
    expect(page).to have_content("Customer-provided outcome recorded")

    delivery = profile.account.weekly_reviews.find_by!(week_of: Date.new(2026, 8, 31))
      .recommendation_deliveries.first!
    customer_email = MondayExperimentMailer.with(recommendation_delivery: delivery).weekly_review
    expect(customer_email.text_part.body.decoded).not_to include("sign in")
    expect(customer_email.text_part.body.decoded).not_to include("dashboard")

    visit pilot_report_admin_weekly_reviews_path
    expect(page).to have_content("Pilot verdict")
    expect(page).to have_content("Approve or Improve")
  end

  def check_evidence(observation)
    find("label", text: observation).find("input[type='checkbox']").check
  end
end
