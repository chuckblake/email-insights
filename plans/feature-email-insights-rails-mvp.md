---
title: Email Insights Rails MVP
status: in-progress
priority: p1
created: 2026-08-07
effort: xlarge
tags: [email-intelligence, ai, lifecycle-marketing, pilot]
---

# Email Insights Rails MVP Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a Rails application that lets an Email Insights operator turn manually supplied, permissioned competitor-email evidence into one agent-proposed, human-qualified Monday Experiment per customer-week, deliver it by email, record the customer's decision, and judge the five-team/two-week pilot.

**Architecture:** Generate the application from Chuck's Rails App Generator, preserving its Rails 8, PostgreSQL, account/authentication, admin, Action Mailer, Solid Queue, AI client, and RSpec conventions. An account-scoped internal operator workflow snapshots evidence into a weekly review, runs a structured AI analysis asynchronously, validates and ranks the returned candidates deterministically, and requires human qualification before queued delivery. Customers need no login: the email is complete in itself, replies are recorded by the operator, and the app retains the evidence-to-decision-to-outcome chain.

**Tech Stack:** Chuck's Rails App Generator v2.3.0 at commit `118ea08`; the generator's Rails `main` default (required by its current Railspress dependency); Ruby 3.3.10; PostgreSQL; Hotwire/Turbo/Stimulus; Tailwind CSS; Solid Queue; Action Mailer; `Ai::Client` with RubyLLM; repo-versioned ERB prompts; `Ai::ResponseParser`; `json-schema`; RSpec fixtures and Cuprite.

## Global Constraints

- Build the repository at `/Users/chuckblake/Documents/Code/email-insights`.
- Generate the Rails application with the internal name `email_insights` so the Ruby module is `EmailInsights`; the hyphen appears only in the containing filesystem path.
- Use `/Users/chuckblake/Documents/Code/chucks-rails-app-generator/bin/generate_app` as the starter, with PostgreSQL, the AI system, and `--app-demo` enabled.
- Follow the generated app's `AGENTS.md`, `docs/plans.md`, `.agents/skills/`, and `docs/conventions/` before implementation. Generated-repo instructions supersede this plan when they are more specific.
- Preserve the approved product contract from `/Users/chuckblake/Documents/ChatGPT/Email Insights/docs/plans/2026-08-07-001-feat-email-insights-monday-experiment-mvp-plan.md` and copy it unchanged to the generated repository's `docs/email-insights/product-contract.md`.
- The application is an internal concierge operations tool for the pilot, not a self-service customer dashboard.
- Collection remains manual and permissioned. Do not add mailbox connections, automated signup, scraping, anti-abuse evasion, or source discovery.
- The AI agent may propose and explain candidates; it may not collect evidence, send without operator confirmation, approve experiments, create campaigns in an ESP, or claim competitor performance.
- Every AI-produced claim must be traceable to evidence records in the current weekly snapshot. Unknown evidence IDs invalidate the complete agent response.
- Never present competitor opens, clicks, revenue, conversions, causal lift, or other unavailable performance as observed fact.
- Produce no more than one qualified candidate for each account and week. If none clears the evidence, novelty, and relevance bar, create an explicit no-recommendation outcome.
- Customer emails must contain the complete recommendation in both text and HTML parts; no customer login or dashboard is required to understand or answer it.
- Use mailto reply actions and manual operator capture for Approve, Improve, and Pass. Do not build inbound email parsing in the MVP.
- Send only through Action Mailer and Solid Queue after an operator explicitly confirms delivery. No recurring schedule is active in the pilot.
- Keep all records account-scoped. Only authenticated staff may access pilot operations and competitor evidence.
- Use RSpec fixtures, not FactoryBot or inline record factories. Never edit `spec/rails_helper.rb` or `spec/spec_helper.rb` for feature-specific setup.
- Run focused specs through `bin/agent-rspec run`, then the full baseline/post workflow and `bin/ci` before completion.

---

## Source and Destination

| Purpose | Absolute path |
|---|---|
| Approved product contract | `docs/email-insights/product-contract.md` |
| Research synthesis | `docs/email-insights/research/2026-08-07-dual-research-synthesis.md` |
| Detailed research | `docs/email-insights/research/2026-08-07-minimum-experience-research.md` |
| This execution plan | `plans/feature-email-insights-rails-mvp.md` |
| Rails generator | `/Users/chuckblake/Documents/Code/chucks-rails-app-generator` |
| Generated application | `/Users/chuckblake/Documents/Code/email-insights` |

After Task 1, run every application command from `/Users/chuckblake/Documents/Code/email-insights`.

## Planned Application Structure

```text
app/
├── controllers/admin/
│   ├── evidence_items_controller.rb
│   ├── pilot_profiles_controller.rb
│   ├── recommendation_decisions_controller.rb
│   ├── weekly_reviews_controller.rb
│   └── weekly_review_revisions_controller.rb
├── jobs/weekly_experiment_analysis_job.rb
├── mailers/monday_experiment_mailer.rb
├── models/
│   ├── analysis_run.rb
│   ├── candidate_evidence.rb
│   ├── candidate_revision.rb
│   ├── competitor_program.rb
│   ├── evidence_item.rb
│   ├── experiment_brief.rb
│   ├── experiment_candidate.rb
│   ├── pilot_profile.rb
│   ├── recommendation_decision.rb
│   ├── recommendation_delivery.rb
│   ├── test_outcome.rb
│   ├── weekly_review.rb
│   └── weekly_review_evidence.rb
├── prompts/weekly_experiment/analyze.text.erb
├── services/weekly_experiment/
│   ├── analysis_prompt.rb
│   ├── analyzer.rb
│   ├── candidate_selector.rb
│   ├── deliverer.rb
│   ├── experiment_brief_builder.rb
│   ├── pilot_report.rb
│   └── trust_validator.rb
└── views/
    ├── admin/evidence_items/
    ├── admin/pilot_profiles/
    ├── admin/weekly_reviews/
    └── monday_experiment_mailer/
config/schemas/weekly_experiment_analysis.json
db/migrate/*_create_monday_experiment_domain.rb
docs/email-insights/operations.md
docs/email-insights/product-contract.md
docs/email-insights/research/
plans/feature-email-insights-rails-mvp.md
spec/
├── fixtures/{pilot_profiles,competitor_programs,evidence_items,weekly_reviews,weekly_review_evidences,analysis_runs,experiment_candidates,candidate_evidences,recommendation_deliveries,recommendation_decisions,candidate_revisions,experiment_briefs,test_outcomes}.yml
├── jobs/weekly_experiment_analysis_job_spec.rb
├── mailers/monday_experiment_mailer_spec.rb
├── models/{pilot_profile,evidence_item,weekly_review,recommendation_decision}_spec.rb
├── requests/admin/{evidence_items,pilot_profiles,recommendation_decisions,weekly_reviews}_spec.rb
├── services/weekly_experiment/{analyzer,candidate_selector,deliverer,experiment_brief_builder,pilot_report,trust_validator}_spec.rb
└── system/admin_runs_monday_experiment_spec.rb
```

## Domain Contracts

The Rails domain uses these public relationships and values consistently:

```ruby
Account has_one :pilot_profile, dependent: :destroy
Account has_many :competitor_programs, dependent: :destroy
Account has_many :evidence_items, dependent: :destroy
Account has_many :weekly_reviews, dependent: :destroy

PilotProfile belongs_to :account
PilotProfile has_many :competitor_programs, through: :account
CompetitorProgram belongs_to :account
EvidenceItem belongs_to :account
EvidenceItem belongs_to :competitor_program
WeeklyReview belongs_to :account
WeeklyReview belongs_to :selected_candidate, class_name: "ExperimentCandidate", optional: true
WeeklyReview has_many :weekly_review_evidences, dependent: :destroy
WeeklyReview has_many :evidence_items, through: :weekly_review_evidences
WeeklyReview has_many :analysis_runs, dependent: :destroy
WeeklyReview has_many :experiment_candidates, dependent: :destroy
WeeklyReview has_many :recommendation_deliveries, -> { order(:sequence) }, dependent: :destroy
WeeklyReview has_many :recommendation_decisions, -> { order(:sequence) }, dependent: :destroy
WeeklyReview has_one :candidate_revision, dependent: :destroy
WeeklyReview has_one :experiment_brief, dependent: :destroy
WeeklyReview has_one :test_outcome, dependent: :destroy
AnalysisRun belongs_to :weekly_review
AnalysisRun belongs_to :initiated_by, class_name: "User"
ExperimentCandidate belongs_to :weekly_review
ExperimentCandidate belongs_to :analysis_run
ExperimentCandidate has_many :candidate_evidences, dependent: :destroy
ExperimentCandidate has_many :evidence_items, through: :candidate_evidences
WeeklyReviewEvidence belongs_to :weekly_review
WeeklyReviewEvidence belongs_to :evidence_item
CandidateEvidence belongs_to :experiment_candidate
CandidateEvidence belongs_to :evidence_item
RecommendationDelivery belongs_to :weekly_review
RecommendationDelivery belongs_to :enqueued_by, class_name: "User"
RecommendationDecision belongs_to :weekly_review
CandidateRevision belongs_to :weekly_review
ExperimentBrief belongs_to :weekly_review
TestOutcome belongs_to :weekly_review
```

Enumerated values:

```ruby
PilotProfile statuses: onboarding, active, completed, withdrawn
EvidenceItem collection_methods: customer_forward, public_archive, research_panel, manual_opt_in
WeeklyReview statuses: collecting, analyzing, review_ready, qualified, delivery_enqueued, decided, failed
WeeklyReview outcome_kinds: experiment, no_recommendation
AnalysisRun statuses: queued, running, succeeded, failed
ExperimentCandidate confidences: low, medium, high
RecommendationDecision actions: approve, improve, pass
RecommendationDecision pass_reasons: irrelevant, already_tested, low_confidence, no_capacity, strategically_wrong
```

An Improve decision may be followed once by a constrained revision and then one terminal Approve or Pass. Approve and Pass are terminal. Original evidence, observed facts, inference, alternative explanation, and scores are immutable after qualification.

---

### Task 1: Generate and establish the Rails repository

**Requirements covered:** foundation for R1–R26

**Files:**
- Generate: `/Users/chuckblake/Documents/Code/email-insights/**`
- Create: `docs/email-insights/product-contract.md`
- Create: `docs/email-insights/research/2026-08-07-dual-research-synthesis.md`
- Create: `docs/email-insights/research/2026-08-07-minimum-experience-research.md`
- Create: `plans/feature-email-insights-rails-mvp.md`

**Interfaces:**
- Produces a clean generated Rails repository with `EmailInsights::Application`, PostgreSQL, AI services, admin authentication, Action Mailer, Solid Queue, RSpec, and app-demo reference code.

- [x] **Step 1: Verify both destination names are safe**

Run:

```bash
test -d /Users/chuckblake/Documents/Code/email-insights
test -z "$(find /Users/chuckblake/Documents/Code/email-insights -mindepth 1 -maxdepth 1 -print -quit)"
test ! -e /Users/chuckblake/Documents/Code/email_insights
git -C /Users/chuckblake/Documents/Code/chucks-rails-app-generator status --short
```

Expected: the hyphenated destination exists and is empty; the temporary underscored destination does not exist; the generator worktree is clean. Stop instead of deleting or overwriting if any assertion fails.

- [x] **Step 2: Generate with the pinned starter configuration**

Run:

```bash
cd /Users/chuckblake/Documents/Code/chucks-rails-app-generator
bin/generate_app email_insights --domain emailinsights.com --description "Agent-assisted competitive email intelligence that turns permissioned evidence into one human-approved lifecycle experiment each week." --app-demo --output-dir /Users/chuckblake/Documents/Code
```

Expected: generator completes, writes `.generator_options.json`, runs setup validation, and creates its initial commit in `/Users/chuckblake/Documents/Code/email_insights`.

- [x] **Step 3: Move the generated repository into the requested path**

Re-run the empty-directory assertion, remove only that empty directory with `rmdir`, and rename the generated repository:

```bash
rmdir /Users/chuckblake/Documents/Code/email-insights
mv /Users/chuckblake/Documents/Code/email_insights /Users/chuckblake/Documents/Code/email-insights
```

Expected: `git -C /Users/chuckblake/Documents/Code/email-insights status --short --branch` reports a clean repository.

- [x] **Step 4: Read the generated repository instructions**

Read completely before changing files:

```text
AGENTS.md
docs/plans.md
docs/conventions/architecture/architecture.md
docs/conventions/data_layer/schema_conventions.md
docs/conventions/data_layer/state_records.md
docs/conventions/domain/multi_tenancy.md
docs/conventions/testing/rspec/overview.md
docs/ai/overview.md
docs/patterns/ai-capability.md
docs/email.md
```

If generated paths differ, locate the equivalent with `rg --files docs .agents` and use the generated source of truth.

- [x] **Step 5: Import the approved planning artifacts**

Copy the product contract and research into the generated repository. Copy this plan's body into `plans/feature-email-insights-rails-mvp.md`, update its Source and Destination section to point to the in-repo files, and prepend the generated repository's required plan metadata:

```bash
mkdir -p docs/email-insights/research plans
cp "/Users/chuckblake/Documents/ChatGPT/Email Insights/docs/plans/2026-08-07-001-feat-email-insights-monday-experiment-mvp-plan.md" docs/email-insights/product-contract.md
cp "/Users/chuckblake/Documents/ChatGPT/Email Insights/research/2026-08-07-email-insights-dual-research-synthesis.md" docs/email-insights/research/2026-08-07-dual-research-synthesis.md
cp "/Users/chuckblake/Documents/ChatGPT/Email Insights/research/2026-08-07-email-insights-minimum-experience-research.md" docs/email-insights/research/2026-08-07-minimum-experience-research.md
cp "/Users/chuckblake/Documents/ChatGPT/Email Insights/docs/superpowers/plans/2026-08-07-email-insights-monday-experiment.md" plans/feature-email-insights-rails-mvp.md
```

Use `apply_patch` to prepend this frontmatter and update the copied Source and Destination table:

```yaml
---
title: Email Insights Rails MVP
status: in-progress
priority: p1
created: 2026-08-07
effort: xlarge
tags: [email-intelligence, ai, lifecycle-marketing, pilot]
---
```

- [x] **Step 6: Establish a full-suite baseline**

Run: `bin/agent-rspec baseline email-insights-rails-mvp`

Expected: the generated suite completes and records its baseline. Investigate generator/setup failures before feature work.

- [x] **Step 7: Commit imported product context**

```bash
git add docs/email-insights plans/feature-email-insights-rails-mvp.md
git commit -m "docs: add Email Insights product contract and build plan"
```

---

### Task 2: Create the account-scoped pilot domain

**Requirements covered:** R3, R4, R8, R9, R10, R18, R20, R21

**Files:**
- Create: the single timestamped file emitted by `bin/rails generate migration CreateMondayExperimentDomain`
- Create: all model files listed under Planned Application Structure
- Modify: `app/models/account.rb`
- Create: domain fixture files listed under Planned Application Structure
- Create: `spec/models/pilot_profile_spec.rb`
- Create: `spec/models/evidence_item_spec.rb`
- Create: `spec/models/weekly_review_spec.rb`
- Create: `spec/models/recommendation_decision_spec.rb`

**Interfaces:**
- Produces the associations and enums in Domain Contracts.
- `WeeklyReview#effective_candidate -> ExperimentCandidate | nil`
- `WeeklyReview#terminal_decision -> RecommendationDecision | nil`
- `WeeklyReview#decision_open? -> true | false`

- [x] **Step 1: Write fixtures and failing model specs**

Use existing `accounts(:default)` and `users(:admin)` fixtures. Add two weekly reviews for the week of `2026-08-10`: one with a qualifying candidate and one quiet-week fixture. Cover these behaviors exactly:

```ruby
RSpec.describe PilotProfile, type: :model do
  it "requires five to ten distinct watchlist programs" do
    profile = pilot_profiles(:default)
    profile.account.competitor_programs = competitor_programs(:alpha, :beta, :gamma, :delta)
    expect(profile).to be_invalid
    expect(profile.errors[:competitor_programs]).to include("must contain 5 to 10 active programs")
  end
end

RSpec.describe EvidenceItem, type: :model do
  it "rejects an unpermissioned collection method" do
    evidence = evidence_items(:welcome_change)
    expect {
      evidence.collection_method = "automated_signup"
    }.to raise_error(ArgumentError, /automated_signup/)
  end
end

RSpec.describe WeeklyReview, type: :model do
  it "is unique by account and week" do
    duplicate = weekly_reviews(:ready).dup
    expect(duplicate).to be_invalid
    expect(duplicate.errors[:week_of]).to include("has already been taken")
  end
end
```

Also test complete lifecycle context, account/competitor consistency, HTTP(S)-only evidence URLs, timezone-aware capture values, 0–2 score validation, five-to-ten active competitors, one review per account/week, decision sequencing, structured Pass reasons, and positive `review_seconds`.

- [x] **Step 2: Run the focused specs and verify failure**

Run: `bin/agent-rspec run spec/models/pilot_profile_spec.rb spec/models/evidence_item_spec.rb spec/models/weekly_review_spec.rb spec/models/recommendation_decision_spec.rb`

Expected: failures for missing tables/constants.

- [x] **Step 3: Add the consolidated migration**

Run `bin/rails generate migration CreateMondayExperimentDomain`, then edit the one emitted `db/migrate/*_create_monday_experiment_domain.rb` file. Do not hardcode a timestamp because it must sort after the generator's account and user migrations.

Create the tables described in Domain Contracts. Every owning association uses a non-null `t.references` with a foreign key except the intentionally optional selected candidate and eventual outcome. JSON arrays default to `[]`; JSON objects default to `{}`; status integers are non-null.

Use this exact column map in addition to Rails timestamps:

```text
pilot_profiles: account_id, lifecycle_lead_email, lifecycle_flows jsonb,
  priorities jsonb, constraints jsonb, preferred_metrics jsonb, status integer,
  paid_or_budgeted boolean, asked_to_continue boolean
competitor_programs: account_id, name, active boolean, source_notes text
evidence_items: account_id, competitor_program_id, source_url,
  comparison_url, captured_at, observation text, collection_method integer,
  retained_until date
weekly_reviews: account_id, week_of date, status integer, outcome_kind integer,
  selected_candidate_id, selection_reason text, reply_code, prepared_at,
  lock_version
weekly_review_evidences: weekly_review_id, evidence_item_id
analysis_runs: weekly_review_id, initiated_by_id, status integer, model,
  response_payload jsonb, error_message text, started_at, completed_at
experiment_candidates: weekly_review_id, analysis_run_id, title,
  lifecycle_stage, observed text, inference text, alternative_explanation text,
  confidence integer, customer_relevance text, hypothesis text, audience,
  trigger text, bounded_change text, exclusions jsonb, primary_metric,
  guardrails jsonb, duration_or_sample_rule, kill_condition text,
  expected_effect text, evidence_score integer, novelty_score integer,
  relevance_score integer, durable_learning boolean, position integer
candidate_evidences: experiment_candidate_id, evidence_item_id
recommendation_deliveries: weekly_review_id, sequence integer, recipient,
  enqueued_at, enqueued_by_id
recommendation_decisions: weekly_review_id, sequence integer, action integer,
  feedback text, pass_reason integer, review_seconds integer,
  judged_new_or_reframed boolean, decided_at
candidate_revisions: weekly_review_id, revision_data jsonb, revised_at
experiment_briefs: weekly_review_id, content text
test_outcomes: weekly_review_id, result, notes text, recorded_at
```

Create these database indexes:

```ruby
add_index :pilot_profiles, :account_id, unique: true
add_index :competitor_programs, [:account_id, :name], unique: true
add_index :weekly_reviews, [:account_id, :week_of], unique: true
add_index :weekly_review_evidences, [:weekly_review_id, :evidence_item_id], unique: true
add_index :candidate_evidences, [:experiment_candidate_id, :evidence_item_id], unique: true
add_index :recommendation_deliveries, [:weekly_review_id, :sequence], unique: true
add_index :recommendation_decisions, [:weekly_review_id, :sequence], unique: true
add_index :candidate_revisions, :weekly_review_id, unique: true
add_index :experiment_briefs, :weekly_review_id, unique: true
add_index :test_outcomes, :weekly_review_id, unique: true
```

Add the selected-candidate foreign key after creating `experiment_candidates` to avoid the circular table order. `recommendation_deliveries.enqueued_by_id` is a non-null foreign key to users.

- [x] **Step 4: Implement validations and state queries**

Use Active Record enums with the exact Domain Contracts values. Implement `effective_candidate` without mutating the selected record:

```ruby
def effective_candidate
  return unless selected_candidate
  return selected_candidate unless candidate_revision

  selected_candidate.dup.tap do |copy|
    candidate_revision.revision_data.each { |attribute, value| copy.public_send("#{attribute}=", value) }
  end
end

def terminal_decision
  recommendation_decisions.where(action: [:approve, :pass]).last
end

def decision_open?
  experiment? && terminal_decision.nil?
end
```

`PilotProfile` validates nonblank lifecycle arrays and exactly 5–10 active competitor programs. `EvidenceItem` accepts only the four enum methods and validates source/comparison URLs with `URI.parse`, allowing only HTTP(S). Models validate account consistency so evidence cannot cross tenants.

- [x] **Step 5: Migrate and pass focused specs**

Run: `bin/rails db:migrate && bin/rails db:test:prepare`

Run: `bin/agent-rspec run spec/models/pilot_profile_spec.rb spec/models/evidence_item_spec.rb spec/models/weekly_review_spec.rb spec/models/recommendation_decision_spec.rb`

Expected: all focused model specs pass.

- [x] **Step 6: Commit the domain foundation**

```bash
git add app/models db/migrate/*_create_monday_experiment_domain.rb db/schema.rb spec/fixtures spec/models
git commit -m "feat: model the Monday Experiment pilot"
```

---

### Task 3: Build the internal onboarding and evidence intake workflow

**Requirements covered:** R1, R3, R4, R8, R19, R20; F1

**Files:**
- Modify: `config/routes.rb`
- Create: `app/controllers/admin/pilot_profiles_controller.rb`
- Create: `app/controllers/admin/evidence_items_controller.rb`
- Create: `app/views/admin/pilot_profiles/{index,show,edit,_form}.html.erb`
- Create: `app/views/admin/evidence_items/{index,new,edit,_form}.html.erb`
- Modify: `app/views/admin/shared/_sidebar.html.erb`
- Create: `spec/requests/admin/pilot_profiles_spec.rb`
- Create: `spec/requests/admin/evidence_items_spec.rb`

**Interfaces:**
- Admin routes: `admin_pilot_profiles`, `admin_pilot_profile`, `admin_pilot_profile_evidence_items`.
- Evidence intake creates only records; it never fetches the submitted URLs.

- [x] **Step 1: Write failing admin request specs**

Follow generated admin authentication helpers and use fixtures:

```ruby
RSpec.describe "Admin evidence items", type: :request do
  describe "POST /admin/pilot_profiles/:pilot_profile_id/evidence_items" do
    context "as an admin" do
      it "records permissioned evidence without fetching its URL" do
        profile = pilot_profiles(:default)
        expect {
          post admin_pilot_profile_evidence_items_path(profile, as: users(:admin)), params: {
            evidence_item: {
              competitor_program_id: competitor_programs(:alpha).id,
              source_url: "https://archive.example/email-123",
              comparison_url: "https://archive.example/email-100",
              captured_at: "2026-08-10T14:00:00Z",
              observation: "The welcome series added a second educational message.",
              collection_method: "customer_forward"
            }
          }
        }.to change(profile.account.evidence_items, :count).by(1)
        expect(response).to redirect_to(admin_pilot_profile_path(profile))
      end
    end

    context "as a guest" do
      it "redirects to sign in" do
        post admin_pilot_profile_evidence_items_path(pilot_profiles(:default))
        expect(response).to redirect_to(new_session_path)
      end
    end
  end
end
```

Also cover updating lifecycle context, adding/deactivating a competitor program, rejecting a competitor from another account, invalid source methods, and regular-user denial via the generated admin constraint.

- [x] **Step 2: Run request specs and verify routing failures**

Run: `bin/agent-rspec run spec/requests/admin/pilot_profiles_spec.rb spec/requests/admin/evidence_items_spec.rb`

Expected: failures for missing routes/controllers.

- [x] **Step 3: Add RESTful admin routes and controllers**

Inside the existing `namespace :admin` block:

```ruby
resources :pilot_profiles do
  resources :evidence_items, except: :show
  resources :weekly_reviews, only: [:new, :create]
end

resources :weekly_reviews, only: [:index, :show] do
  post :analyze, on: :member
  post :qualify, on: :member
  post :deliver, on: :member
end
```

Scope every lookup through `PilotProfile.includes(:account).find(params[:pilot_profile_id])` and then through that account's associations. Strong parameters permit only the documented lifecycle arrays, competitor fields, and evidence fields. Convert multi-line lifecycle inputs into stripped, unique arrays in a form object or a private normalization method; never accept `account_id` from params.

- [x] **Step 4: Build the operator views using generated admin patterns**

The profile show page displays lifecycle context, active 5–10 program watchlist, recent evidence, permission method, source and comparison links, and timestamps. The evidence form includes this fixed warning above submit:

```text
Add only customer-approved or otherwise permissioned evidence. Email Insights does not automate signups, bypass access controls, or fetch the URL you enter.
```

Use the generated app's form builder, page-title, table, flash, and admin navigation conventions. Do not create a customer-facing route.

- [x] **Step 5: Pass request specs and smoke the pages**

Run: `bin/agent-rspec run spec/requests/admin/pilot_profiles_spec.rb spec/requests/admin/evidence_items_spec.rb`

Expected: all request specs pass.

Run `bin/dev`, sign in as the generated admin, create/edit one profile, and add one evidence item. Confirm no network request is made to the evidence URL.

- [x] **Step 6: Commit operator intake**

```bash
git add config/routes.rb app/controllers/admin app/views/admin spec/requests/admin
git commit -m "feat: add permissioned evidence intake"
```

---

### Task 4: Add the evidence-grounded analysis agent

**Requirements covered:** R5, R8, R9, R10, R11, R12, R13, R19; AE1, AE3, AE7, AE8

**Files:**
- Create: `app/prompts/weekly_experiment/analyze.text.erb`
- Create: `app/services/weekly_experiment/analysis_prompt.rb`
- Create: `app/services/weekly_experiment/analyzer.rb`
- Create: `app/services/weekly_experiment/trust_validator.rb`
- Create: `app/jobs/weekly_experiment_analysis_job.rb`
- Create: `config/schemas/weekly_experiment_analysis.json`
- Create: `spec/services/weekly_experiment/analyzer_spec.rb`
- Create: `spec/services/weekly_experiment/trust_validator_spec.rb`
- Create: `spec/jobs/weekly_experiment_analysis_job_spec.rb`

**Interfaces:**

```ruby
WeeklyExperiment::Analyzer.call(review:, initiated_by:) -> AnalysisRun
WeeklyExperiment::TrustValidator.call!(review:, payload:) -> true
WeeklyExperimentAnalysisJob.perform_later(account_id, weekly_review_id, initiated_by_id)
```

- [x] **Step 1: Write the failing trust and analyzer specs**

Stub only the outgoing `Ai::Client.from_prompt(prompt).ask` call. Use a complete JSON response fixture with two candidates and known evidence IDs. Assert the analyzer creates candidates and candidate-evidence joins in one transaction.

Add explicit rejection specs:

```ruby
it "rejects a citation outside the review evidence snapshot" do
  payload = valid_payload.deep_dup
  payload["candidates"][0]["evidence_item_ids"] = [999_999]
  expect {
    described_class.call!(review: weekly_reviews(:collecting), payload: payload)
  }.to raise_error(WeeklyExperiment::TrustValidator::UntrustedResponse, /unknown evidence/)
end

it "rejects competitor performance language in observed facts" do
  payload = valid_payload.deep_dup
  payload["candidates"][0]["observed"] = "Conversion rate increased by 18%."
  expect {
    described_class.call!(review: weekly_reviews(:collecting), payload: payload)
  }.to raise_error(WeeklyExperiment::TrustValidator::UntrustedResponse, /unsupported competitor performance/)
end
```

Also test missing customer context, an empty evidence snapshot, malformed JSON, schema failure, provider failure, account attribution in the prompt, and no partial candidates after a failed transaction.

- [x] **Step 2: Run focused specs and verify missing constants**

Run: `bin/agent-rspec run spec/services/weekly_experiment/trust_validator_spec.rb spec/services/weekly_experiment/analyzer_spec.rb spec/jobs/weekly_experiment_analysis_job_spec.rb`

Expected: failures for missing services/job.

- [x] **Step 3: Define the structured response schema and prompt**

The JSON schema requires a top-level `candidates` array with at most three items. Every item requires:

```text
title, lifecycle_stage, observed, inference, alternative_explanation,
confidence, customer_relevance, hypothesis, audience, trigger,
bounded_change, exclusions, primary_metric, guardrails,
duration_or_sample_rule, kill_condition, expected_effect,
evidence_score, novelty_score, relevance_score, durable_learning,
evidence_item_ids
```

Scores are integers `0..2`; `confidence` is `low|medium|high`; arrays contain strings; evidence IDs are integers. Set `additionalProperties: false` at every object level.

The prompt must serialize the pilot profile and only the review's snapshotted evidence. Its system instruction says:

```text
You are an evidence-grounded lifecycle experiment analyst. Return only JSON matching the supplied contract. Distinguish observation from inference, cite only supplied evidence IDs, give a plausible alternative explanation, and propose one bounded customer test. Never infer competitor opens, clicks, revenue, conversions, causal lift, audience size, or business performance. Prefer durable lifecycle learning over creative imitation. Return an empty candidates array when the evidence does not support a useful test.
```

Use `Ai::Promptable`, model `claude-sonnet-4-5`, temperature `0.2`, purpose `weekly_experiment_analysis`, and render dynamic content through `Ai::Prompt.render("weekly_experiment/analyze", profile: profile_payload, evidence: evidence_payload)`. Set the prompt's `account` and `user` so the generated `AiCall` ledger and budget controls apply.

- [x] **Step 4: Implement parsing, schema validation, and persistence**

`Analyzer` performs these operations in order:

```ruby
response = Ai::Client.from_prompt(prompt).ask
payload = Ai::ResponseParser.new(required_keys: [:candidates], strict: true).parse!(response)
schema = JSON.parse(Rails.root.join("config/schemas/weekly_experiment_analysis.json").read)
JSON::Validator.validate!(schema, payload.deep_stringify_keys)
WeeklyExperiment::TrustValidator.call!(review: review, payload: payload)
persist_candidates!(analysis_run, payload.fetch("candidates"))
```

The trust validator checks evidence IDs against `review.evidence_item_ids`, checks lifecycle stage against `pilot_profile.lifecycle_flows`, rejects unsupported observed phrases (`open rate`, `click rate`, `ctr`, `revenue`, `conversion rate`, `causal lift`, `performance lift`), and requires nonblank observed/inference/alternative fields. It does not scan the customer's hypothesis or primary metric, where owned metrics are valid.

Persist the raw parsed response on `AnalysisRun.response_payload`. Never persist API credentials or hidden chain-of-thought.

- [x] **Step 5: Implement safe asynchronous state transitions**

The job uses ID-only arguments per the generated repository's background-job convention and `limits_concurrency to: 1, key: ->(_account_id, weekly_review_id, *) { "weekly_review_#{weekly_review_id}" }`. Retry `Ai::RateLimitError`, `Ai::TimeoutError`, and `Ai::ConnectionError` with polynomial backoff. On validation or permanent AI failure, mark the analysis run and review failed with a concise error; unexpected errors are logged and re-raised in test/development.

On success, mark the run succeeded and review `review_ready`. Do not select, qualify, or deliver from this job.

- [x] **Step 6: Pass focused specs and commit**

Run: `bin/agent-rspec run spec/services/weekly_experiment/trust_validator_spec.rb spec/services/weekly_experiment/analyzer_spec.rb spec/jobs/weekly_experiment_analysis_job_spec.rb`

Expected: all agent specs pass without network access.

```bash
git add app/prompts app/services/weekly_experiment app/jobs/weekly_experiment_analysis_job.rb config/schemas spec/services/weekly_experiment spec/jobs/weekly_experiment_analysis_job_spec.rb
git commit -m "feat: add evidence-grounded experiment agent"
```

---

### Task 5: Select and human-qualify one weekly outcome

**Requirements covered:** R5, R6, R13, R19; AE1, AE2, AE7

**Files:**
- Create: `app/services/weekly_experiment/candidate_selector.rb`
- Create: `spec/services/weekly_experiment/candidate_selector_spec.rb`
- Create: `app/controllers/admin/weekly_reviews_controller.rb`
- Create: `app/views/admin/weekly_reviews/{index,show,new,_form}.html.erb`
- Create: `spec/requests/admin/weekly_reviews_spec.rb`
- Modify: `config/routes.rb`

**Interfaces:**

```ruby
WeeklyExperiment::CandidateSelector.call(review:) -> ExperimentCandidate | nil
POST /admin/pilot_profiles/:pilot_profile_id/weekly_reviews
POST /admin/weekly_reviews/:id/analyze
POST /admin/weekly_reviews/:id/qualify
```

- [x] **Step 1: Write failing selector specs**

Eligibility requires all three scores at least `1` and total at least `5`. Ranking sorts by total score, durable learning, evidence score, relevance score, then candidate ID for determinism.

```ruby
it "returns nil when no candidate clears every threshold" do
  experiment_candidates(:welcome_gap).update!(relevance_score: 0)
  expect(described_class.call(review: weekly_reviews(:ready))).to be_nil
end

it "prefers durable learning when scores tie" do
  reusable = experiment_candidates(:welcome_gap)
  imitation = experiment_candidates(:creative_copy)
  expect(described_class.call(review: reusable.weekly_review)).to eq(reusable)
end
```

- [x] **Step 2: Write failing weekly-review request specs**

Test admin-only creation with an explicit evidence snapshot, enqueueing analysis once, qualifying the deterministic winner, qualifying a quiet week when the candidates array is empty/weak, rejecting qualification while analysis is running, and idempotently returning an already-qualified outcome.

- [x] **Step 3: Run focused specs and verify failures**

Run: `bin/agent-rspec run spec/services/weekly_experiment/candidate_selector_spec.rb spec/requests/admin/weekly_reviews_spec.rb`

Expected: missing service/routes/actions.

- [x] **Step 4: Implement selection and qualification**

Implement the selector:

```ruby
eligible = review.experiment_candidates.select do |candidate|
  scores = [candidate.evidence_score, candidate.novelty_score, candidate.relevance_score]
  scores.all? { |score| score >= 1 } && scores.sum >= 5
end

eligible.min_by do |candidate|
  [-candidate.total_score, -(candidate.durable_learning? ? 1 : 0),
   -candidate.evidence_score, -candidate.relevance_score, candidate.id]
end
```

Add `ExperimentCandidate#total_score`. Qualification runs under `review.with_lock`, repeats the trust validation against persisted candidates, and writes one immutable outcome:

- winner: `outcome_kind=experiment`, selected candidate, `selection_reason="Highest-ranked candidate cleared evidence, novelty, and relevance thresholds."`;
- no winner: `outcome_kind=no_recommendation`, no selected candidate, `selection_reason="No candidate cleared the evidence, novelty, and relevance threshold."`.

Generate `reply_code` with `SecureRandom.base58(10)` and set `prepared_at`. Never create a forced candidate for an empty agent response.

- [x] **Step 5: Build the operator review screen**

Show the snapshotted evidence, AI run status and cost from `AiCall` purpose/account scopes, all proposed candidates and score breakdowns, the deterministic winner, observed/inferred/alternative blocks, and a qualification checklist. The only post-analysis actions are `Qualify outcome` and `Run analysis again`; neither sends email.

- [x] **Step 6: Pass focused specs and commit**

Run: `bin/agent-rspec run spec/services/weekly_experiment/candidate_selector_spec.rb spec/requests/admin/weekly_reviews_spec.rb`

Expected: all selection and request specs pass.

```bash
git add app/models/experiment_candidate.rb app/services/weekly_experiment/candidate_selector.rb app/controllers/admin/weekly_reviews_controller.rb app/views/admin/weekly_reviews config/routes.rb spec/services/weekly_experiment/candidate_selector_spec.rb spec/requests/admin/weekly_reviews_spec.rb
git commit -m "feat: qualify one weekly recommendation"
```

---

### Task 6: Deliver the complete Monday Experiment email

**Requirements covered:** R2, R7, R8, R9, R11, R12; AE1, AE2, AE3

**Files:**
- Create: `app/mailers/monday_experiment_mailer.rb`
- Create: `app/views/monday_experiment_mailer/weekly_review.html.erb`
- Create: `app/views/monday_experiment_mailer/weekly_review.text.erb`
- Create: `app/services/weekly_experiment/deliverer.rb`
- Create: `spec/mailers/monday_experiment_mailer_spec.rb`
- Create: `spec/services/weekly_experiment/deliverer_spec.rb`
- Create: `spec/mailers/previews/monday_experiment_mailer_preview.rb`

**Interfaces:**

```ruby
MondayExperimentMailer.with(recommendation_delivery: delivery).weekly_review
WeeklyExperiment::Deliverer.call(review:, delivered_by:) -> RecommendationDelivery
```

- [x] **Step 1: Write failing mailer specs**

Verify `to`, generated-app `from`, support `reply_to`, subject, multipart content, and the complete text body. The experiment body must contain lifecycle stage, customer relevance, observed facts, inference, alternative explanation, confidence, hypothesis, audience, trigger, one change, exclusions, metric, guardrails, duration/sample rule, kill condition, expected effect, and every cited source/comparison URL.

Verify the no-recommendation body names the evidence window and says no candidate cleared the bar without rendering an experiment or fake decision CTA.

- [x] **Step 2: Write the failing deliverer specs**

Assert delivery is rejected before qualification, rejected without an active profile, enqueued exactly once per version, never automatically invoked by analysis/qualification, and records the recipient, enqueue time, sequence, and operator user ID.

- [x] **Step 3: Run focused specs and verify failures**

Run: `bin/agent-rspec run spec/mailers/monday_experiment_mailer_spec.rb spec/services/weekly_experiment/deliverer_spec.rb`

Expected: missing mailer/service.

- [x] **Step 4: Implement the mailer and reply actions**

Follow generated email conventions: both HTML and text, one simple visual hierarchy, shared mailer partials, and no tracking pixel. The text part is canonical and sufficient on its own.

For an experiment, render:

```text
Email Insights — Monday Experiment
Week of: <%= @review.week_of.iso8601 %>
Lifecycle stage: <%= @candidate.lifecycle_stage %>

WHY THIS MATTERS TO YOU
<%= @candidate.customer_relevance %>
OBSERVED
<%= @candidate.observed %>
INFERENCE
<%= @candidate.inference %>
ALTERNATIVE EXPLANATION
<%= @candidate.alternative_explanation %>
CONFIDENCE
<%= @candidate.confidence %>
THE MONDAY EXPERIMENT
Hypothesis / Audience / Trigger / Change / Exclusions / Primary metric /
Guardrails / Duration or sample rule / Kill condition / Expected effect

EVIDENCE
[captured timestamp] Program — source URL — comparison URL

DECIDE
Reply with APPROVE, IMPROVE, or PASS and keep reference [reply_code] in the subject.
For IMPROVE, name the context, audience, metric, timing, or hypothesis to change.
For PASS, use irrelevant, already tested, low confidence, no capacity, or strategically wrong.
```

The HTML version may use three mailto buttons but must not require a website visit. Use `ERB::Util.url_encode` for subject/body parameters.

- [x] **Step 5: Implement explicit, idempotent queued delivery**

`Deliverer.call` runs under a row lock and requires a qualified experiment or qualified no-recommendation. It uses delivery sequence 1 before revision and sequence 2 after revision. It returns the existing same-sequence delivery when already enqueued; otherwise it creates `RecommendationDelivery`, calls `MondayExperimentMailer.with(recommendation_delivery: delivery).weekly_review.deliver_later`, and transitions the review to `delivery_enqueued`. The mailer renders `selected_candidate` for sequence 1 and `effective_candidate` for sequence 2, so a queued initial job cannot accidentally pick up a later revision. This makes retries idempotent while allowing exactly one explicitly confirmed revised email.

Add the delivery action/button to the admin review screen with a confirmation dialog saying the exact recipient address. No recurring task calls this service.

- [x] **Step 6: Pass specs, preview both outcomes, and commit**

Run: `bin/agent-rspec run spec/mailers/monday_experiment_mailer_spec.rb spec/services/weekly_experiment/deliverer_spec.rb`

Open `/rails/mailers/monday_experiment_mailer/weekly_review` for experiment and no-recommendation fixtures. Confirm both render and the text part is complete.

```bash
git add app/mailers/monday_experiment_mailer.rb app/views/monday_experiment_mailer app/services/weekly_experiment/deliverer.rb app/controllers/admin/weekly_reviews_controller.rb app/views/admin/weekly_reviews spec/mailers spec/services/weekly_experiment/deliverer_spec.rb
git commit -m "feat: deliver the Monday Experiment by email"
```

---

### Task 7: Capture decisions, revisions, artifacts, and outcomes

**Requirements covered:** R14, R15, R16, R17, R18; AE4, AE5, AE6

**Files:**
- Create: `app/controllers/admin/recommendation_decisions_controller.rb`
- Create: `app/controllers/admin/weekly_review_revisions_controller.rb`
- Create: `app/services/weekly_experiment/experiment_brief_builder.rb`
- Create: `app/views/admin/weekly_reviews/_decision_form.html.erb`
- Create: `app/views/admin/weekly_reviews/_revision_form.html.erb`
- Create: `spec/requests/admin/recommendation_decisions_spec.rb`
- Create: `spec/services/weekly_experiment/experiment_brief_builder_spec.rb`
- Modify: `config/routes.rb`

**Interfaces:**

```ruby
WeeklyExperiment::ExperimentBriefBuilder.call(review:) -> ExperimentBrief
POST /admin/weekly_reviews/:weekly_review_id/recommendation_decisions
POST /admin/weekly_reviews/:weekly_review_id/revision
```

- [x] **Step 1: Write failing decision request specs**

Cover exact transitions:

- no prior decision accepts Approve, Improve, or Pass;
- Improve requires feedback and positive review seconds;
- after Improve, only one revision and then Approve or Pass are accepted;
- a second Improve is rejected;
- Pass requires one enum reason;
- Approve/Pass terminal states reject further decisions;
- no-recommendation reviews reject card decisions;
- non-admins cannot create decisions;
- account evidence and original candidate fields remain unchanged by revision.

Allowed revision keys are exactly:

```ruby
%w[customer_relevance hypothesis audience primary_metric duration_or_sample_rule]
```

- [x] **Step 2: Write the failing experiment-brief specs**

Assert Approve creates one `ExperimentBrief`, uses revised values where present, contains the original observed/inferred/alternative text and all original evidence URLs, is idempotent, and never creates a campaign or external task.

- [x] **Step 3: Run focused specs and verify failures**

Run: `bin/agent-rspec run spec/requests/admin/recommendation_decisions_spec.rb spec/services/weekly_experiment/experiment_brief_builder_spec.rb`

Expected: missing routes/controllers/service.

- [x] **Step 4: Implement transactional decision transitions**

Extend the existing admin routes:

```ruby
resources :weekly_reviews, only: [:index, :show] do
  resource :revision, only: :create, controller: "weekly_review_revisions"
  resources :recommendation_decisions, only: :create
end
```

Use `review.with_lock`. Decision IDs are ordinary Active Record IDs; sequence is deterministic `1` or `2` and protected by the unique database index. On first Approve, build the artifact and mark decided in the same transaction. On Improve, store feedback as sequence 1 and keep the review open. On final Approve/Pass, store sequence 2 and mark decided.

Reject keys outside the revision allowlist before persistence. Store changes as a string-keyed JSON object and move the review from `delivery_enqueued` back to `qualified`. Render the revised email for operator preview, but require a second explicit delivery confirmation before enqueueing it.

- [x] **Step 5: Implement the Markdown experiment brief**

The builder writes Markdown to `ExperimentBrief.content`, not the filesystem. Include account, week, lifecycle stage, hypothesis, audience, trigger, bounded change, exclusions, primary metric, guardrails, duration/sample rule, kill condition, expected effect, observed fact, inference, alternative explanation, confidence, and citations. Add a controller response to download it as `{account-slug}-{week_of}-experiment.md`.

The artifact is the MVP planning handoff; do not integrate Linear, an ESP, or another task system.

- [x] **Step 6: Add eventual result capture**

On the admin review page, add a form for a customer-provided result and notes after approval. Store the text verbatim with `recorded_at`; never calculate or infer lift. Add fields for `paid_or_budgeted` and `asked_to_continue` on the pilot profile closeout form.

- [x] **Step 7: Pass focused specs and commit**

Run: `bin/agent-rspec run spec/requests/admin/recommendation_decisions_spec.rb spec/services/weekly_experiment/experiment_brief_builder_spec.rb`

```bash
git add app/controllers/admin app/services/weekly_experiment/experiment_brief_builder.rb app/views/admin/weekly_reviews config/routes.rb spec/requests/admin/recommendation_decisions_spec.rb spec/services/weekly_experiment/experiment_brief_builder_spec.rb
git commit -m "feat: close the experiment decision loop"
```

---

### Task 8: Report Proceed, Reframe, or Stop for the pilot

**Requirements covered:** R21, R22, R23, R24, R25, R26

**Files:**
- Create: `app/services/weekly_experiment/pilot_report.rb`
- Create: `spec/services/weekly_experiment/pilot_report_spec.rb`
- Modify: `app/controllers/admin/weekly_reviews_controller.rb`
- Create: `app/views/admin/weekly_reviews/pilot_report.html.erb`
- Modify: `config/routes.rb`

**Interfaces:**

```ruby
WeeklyExperiment::PilotReport.call(scope: WeeklyReview.all) -> WeeklyExperiment::PilotReport::Result
Result#verdict -> :proceed | :reframe | :stop
Result#metrics -> Hash
Result#reasons -> Array<String>
```

- [x] **Step 1: Write failing threshold specs**

Define one fixture-backed ten-customer-week scope and mutate its decision fixtures inside transactional examples to represent a passing pilot, hard stop, and borderline reframe:

```ruby
let(:pilot_reviews) do
  %i[
    pilot_alpha_week_one pilot_alpha_week_two
    pilot_beta_week_one pilot_beta_week_two
    pilot_gamma_week_one pilot_gamma_week_two
    pilot_delta_week_one pilot_delta_week_two
    pilot_epsilon_week_one pilot_epsilon_week_two
  ].map { |name| weekly_reviews(name) }
end
let(:scope) { WeeklyReview.where(id: pilot_reviews.map(&:id)) }

it "proceeds only when every product-contract gate passes" do
  result = described_class.call(scope: scope)
  expect(result.verdict).to eq(:proceed)
  expect(result.metrics.fetch(:customer_weeks)).to eq(10)
end

it "stops when fewer than three customer-weeks reach terminal approval" do
  pilot_reviews.drop(2).each do |review|
    decision = review.recommendation_decisions.last
    decision.update!(action: :pass, pass_reason: :no_capacity, judged_new_or_reframed: false)
    review.experiment_brief&.destroy!
  end
  result = described_class.call(scope: scope)
  expect(result.verdict).to eq(:stop)
  expect(result.reasons).to include("Fewer than 3 of 10 customer-weeks reached approval after the improvement opportunity.")
end
```

Do not add a production-only cohort column. Each example rolls back its fixture mutations.

- [x] **Step 2: Run focused specs and verify missing service**

Run: `bin/agent-rspec run spec/services/weekly_experiment/pilot_report_spec.rb`

Expected: missing `WeeklyExperiment::PilotReport`.

- [x] **Step 3: Implement metric calculations**

Calculate distinct accounts and account-weeks, latest decision per review, terminal approvals, revised-but-awaiting-final-decision reviews, accounts approving in both weeks, approved cards judged new/reframed, experiment briefs created within seven days of approval, median/max review seconds, budget actions, and continuation requests.

Proceed requires all:

```ruby
complete = teams == 5 && customer_weeks == 10
behavior = approved_or_improved >= 6 && teams_approving_both_weeks >= 3 && new_or_reframed_ratio >= 0.5
handoff = artifact_within_seven_days_ratio >= 0.5
usability = median_review_seconds < 300 && maximum_review_seconds <= 600
commercial = teams_paid_or_budgeted >= 2 && teams_asking_to_continue >= 3
```

Apply hard stops first: fewer than three terminal approvals after the allowed Improve opportunity, zero experiment briefs, or zero concrete budget actions. If any hard stop fires, verdict is Stop. If all proceed gates pass, verdict is Proceed. Otherwise verdict is Reframe. Return every failed gate as a plain-language reason.

- [x] **Step 4: Render the internal report**

Add an admin-only report route and a table with metric, contract target, actual, and pass/fail. Show quiet weeks in the denominator. Display the uppercase verdict and every reason; do not obscure a Stop verdict with engagement vanity metrics.

- [x] **Step 5: Pass focused specs and commit**

Run: `bin/agent-rspec run spec/services/weekly_experiment/pilot_report_spec.rb`

```bash
git add app/services/weekly_experiment/pilot_report.rb app/controllers/admin/weekly_reviews_controller.rb app/views/admin/weekly_reviews/pilot_report.html.erb config/routes.rb spec/services/weekly_experiment/pilot_report_spec.rb
git commit -m "feat: evaluate the concierge pilot"
```

---

### Task 9: Prove and document the complete human-in-the-loop flow

**Requirements covered:** R1–R26; F1–F4

**Files:**
- Create: `spec/system/admin_runs_monday_experiment_spec.rb`
- Create: `docs/email-insights/operations.md`
- Modify: `README.md`
- Modify: `APP_GENERATOR_VERSION.md`

**Interfaces:**
- A staff operator can complete onboarding → evidence snapshot → agent analysis → qualification → delivery → decision → artifact → outcome → pilot report.

- [ ] **Step 1: Write the failing critical-path system spec**

Use Cuprite and the generated admin sign-in helper. Stub the AI boundary with the same valid JSON used in the analyzer spec. Exercise the UI from pilot profile through evidence and weekly review, perform the analysis job, qualify, enqueue mail, record Approve, download the brief, and verify the report reflects the decision. Assert the customer never needs a session or customer-facing dashboard.

- [ ] **Step 2: Run the system spec and fix only integration gaps**

Run: `bin/agent-rspec run spec/system/admin_runs_monday_experiment_spec.rb`

Expected before integration fixes: the first missing link in the operator flow. Add only routing/view wiring required by the already-tested services.

- [ ] **Step 3: Write the operator runbook**

Document:

1. local setup and required OpenAI/Anthropic credential configuration;
2. staff sign-in and account/pilot onboarding;
3. five-to-ten program watchlist rule;
4. permissioned evidence methods and forbidden collection behavior;
5. weekly evidence snapshot and agent analysis;
6. score rubric (`0` missing, `1` plausible/limited, `2` strong/specific) and quiet-week rule;
7. mandatory human qualification checklist;
8. explicit delivery confirmation and Letter Opener preview in development;
9. manual reply capture for Approve, Improve, and Pass;
10. constrained revision and final decision;
11. experiment-brief download, eventual result, and commercial-signal capture;
12. two-week/five-team pilot report and Proceed/Reframe/Stop interpretation;
13. account data export/deletion and evidence retention review.

The qualification checklist verifies source permission, snapshot membership, timestamps/comparisons, observed/inferred separation, alternative explanation, no unsupported performance claims, one bounded change, complete metric/guardrail/sample/kill fields, and absence of customer secrets in the outgoing email.

- [ ] **Step 4: Record generator divergence accurately**

Add one line to the newest-first divergence log in `APP_GENERATOR_VERSION.md`:

```text
- Added the Email Insights account-scoped concierge analysis, recommendation, and pilot-reporting domain; retained the generator's auth, admin, AI, mailer, jobs, and test architecture.
```

Do not describe normal app-specific models as a generator defect.

- [ ] **Step 5: Run full verification**

Run:

```bash
bin/agent-rspec post email-insights-rails-mvp
bin/agent-rspec diff email-insights-rails-mvp
bin/rubocop
bin/brakeman
bin/ci
git status --short
```

Expected: feature specs pass; no new failures versus baseline; style, security, and CI pass; only intended files remain changed. Inspect one experiment and one no-recommendation email through Letter Opener before claiming completion.

- [ ] **Step 6: Commit the verified MVP**

```bash
git add spec/system/admin_runs_monday_experiment_spec.rb docs/email-insights/operations.md README.md APP_GENERATOR_VERSION.md
git commit -m "docs: complete the Email Insights pilot workflow"
```

---

## Acceptance Coverage Matrix

| Product contract | Implementation proof |
|---|---|
| R1–R4: lifecycle lead, watchlist, owned context | Pilot profile, competitor programs, admin onboarding |
| R5–R6: weekly analysis and one/none result | AI analysis job, deterministic selector, human qualification |
| R7–R10: email, citations, epistemic trust | Multipart mailer, evidence joins, trust validator |
| R11–R13: bounded experiment and durable learning | Structured schema, candidate model, tie-break policy |
| R14–R18: decision and learning loop | Decision records, constrained revision, brief, outcome |
| R19–R20: concierge/compliance boundary | Manual intake, operator gates, no collector or scheduler |
| R21–R26: pilot validation | Pilot report boundary specs and admin report |

## Deliberate Deferrals

- Gmail, Outlook, Superhuman, ESP, Slack, Linear, or project-management integrations
- automated competitor subscription, collection, parsing, or source discovery
- inbound reply webhooks or automatic decision parsing
- autonomous qualification, sending, campaign creation, or campaign approval
- customer dashboard, archive search, analyst chat, and category-wide benchmarks
- scheduled weekly generation before the concierge pilot passes
- automated result ingestion or competitor performance estimation
- billing, public signup, and production deployment work not required to run the pilot

## Final Definition of Done

- The repository exists at `/Users/chuckblake/Documents/Code/email-insights` and records generator v2.3.0 / commit `118ea08` provenance.
- The generated app's baseline remains green and all feature specs pass through `bin/ci`.
- A staff operator can onboard five-to-ten programs, record permissioned evidence, and snapshot it into a weekly review.
- The AI call is account-attributed, asynchronous, schema-validated, citation-checked, and incapable of silently introducing unknown sources.
- The system deterministically offers one qualified candidate or an explicit no-recommendation outcome, and a human must confirm it before delivery.
- The complete evidence-backed card is understandable and actionable from the email alone.
- Approve, Improve, and Pass preserve the evidence chain; Improve permits one constrained revision; Approve creates a downloadable Markdown brief.
- Customer-provided outcomes and commercial signals are retained without invented performance claims.
- A five-team/two-week dataset returns deterministic Proceed, Reframe, or Stop verdicts at the approved thresholds.
- No automated collection, inbound email parser, recurring send, ESP action, or customer dashboard is present.
