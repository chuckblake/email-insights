require "system_helper"

RSpec.describe "Admin runs the Monday Experiment", type: :system do
  include ActiveJob::TestHelper
  include WeeklyExperimentPayloads

  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items

  let(:profile) { pilot_profiles(:default_profile) }
  let(:admin) { users(:admin_user) }
  let(:client) { instance_double(Ai::Clients::RubyLLM) }
  let(:review) { profile.account.weekly_reviews.find_by!(week_of: Date.new(2026, 8, 31)) }
  let(:observation) { "Alpha added a third educational welcome message." }
  let(:result) { "Customer reported a positive directional result." }

  after do
    clear_enqueued_jobs
    clear_performed_jobs
    ActionMailer::Base.deliveries.clear
  end

  it "moves permissioned evidence through analysis, qualification, delivery, approval, and reporting" do
    sign_in_as(admin, path: admin_pilot_profile_path(profile))

    click_link "Add evidence"
    select competitor_programs(:alpha).name, from: "Competitor program"
    fill_in "Source url", with: "https://archive.example/system/welcome-3"
    fill_in "Comparison url", with: evidence_items(:welcome_change).source_url
    fill_in "Observation", with: observation
    select "Customer forward", from: "Collection method"
    click_button "Create Evidence item"
    expect(page).to have_content("Evidence recorded")

    click_link "New weekly review"
    fill_in "Week of", with: "2026-08-31"
    check_evidence(observation)
    check_evidence(evidence_items(:post_purchase_change).observation)
    click_button "Create weekly review"
    expect(page).to have_content("Weekly review created")

    expect(review.evidence_items.pluck(:observation)).to contain_exactly(observation, evidence_items(:post_purchase_change).observation)
    expect(Ai::Client).to receive(:from_prompt).once do |prompt|
      expect(prompt.content).to include(observation, evidence_items(:post_purchase_change).observation)
      expect(prompt.content).not_to include(evidence_items(:other_evidence).observation)
      expect(prompt.content).not_to include(evidence_items(:welcome_change).observation)
      client
    end
    expect(client).to receive(:ask).once.and_return(valid_weekly_experiment_payload(review).to_json)
    click_button "Run analysis"
    expect(page).to have_content("Analysis enqueued")
    run_job(WeeklyExperimentAnalysisJob)
    page.refresh
    expect(page).to have_button("Qualify outcome")
    expect(page).to have_content("Teach before the first offer")

    click_button "Qualify outcome"
    expect(page).to have_content("Outcome qualified")
    winner = review.reload.selected_candidate
    expect(winner.title).to eq("Teach before the first offer")
    expect(winner.weekly_review).to eq(review)
    expect(winner.evidence_items).to be_present
    expect(winner.evidence_item_ids - review.evidence_item_ids).to be_empty

    accept_confirm(/lifecycle@example.com/) { click_button "Send recommendation" }
    expect(page).to have_content("Recommendation queued for lifecycle@example.com")
    expect(review.recommendation_deliveries.sole.recipient).to eq(profile.lifecycle_lead_email)
    run_job(ActionMailer::MailDeliveryJob)
    customer_email = ActionMailer::Base.deliveries.last
    expect(customer_email.to).to eq([profile.lifecycle_lead_email])
    expect(customer_email.text_part.body.decoded).not_to include("sign in")
    expect(customer_email.text_part.body.decoded).not_to include("dashboard")

    select "Approve", from: "Action"
    fill_in "Review seconds", with: "90"
    check "Customer judged this new or meaningfully reframed"
    click_button "Record decision"
    expect(page).to have_content("Decision recorded")
    expect(page).to have_link("Download Markdown brief")
    expect(review.reload.terminal_decision).to be_action_approve

    fill_in "Result", with: result
    fill_in "Notes", with: "Verbatim customer report; no inferred lift."
    click_button "Record result"
    expect(page).to have_content("Customer-provided outcome recorded")

    expect(page).to have_content(winner.title)
    expect(page).to have_field("Result", with: result)

    visit pilot_report_admin_weekly_reviews_path(from: review.week_of, to: review.week_of)
    expect(page).to have_content("Pilot verdict")
    within(".admin-table__row", text: "Approve or Improve") do
      expect(page).to have_css("div", exact_text: "1")
    end
    within(".admin-table__row", text: "Brief within 7 days") do
      expect(page).to have_css("div", exact_text: "100%")
    end
    expect(enqueued_jobs).to be_empty
  end

  def setup_fixtures(...)
    measure("fixtures") { super }
  end

  def run_job(job)
    expect(enqueued_jobs.sole.fetch(:job)).to eq(job)
    measure(job.name) { perform_enqueued_jobs(only: job) }
  end

  def measure(label)
    return yield unless ENV["SYSTEM_SPEC_TIMING"] == "1"

    start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    yield
  ensure
    warn format("[Monday Experiment] %s %.3fs", label, Process.clock_gettime(Process::CLOCK_MONOTONIC) - start) if start
  end

  def check_evidence(observation)
    find("label", text: observation).find("input[type='checkbox']").check
  end
end
