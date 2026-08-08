# Email Insights Concierge Operations

This runbook covers the two-week, five-team Monday Experiment pilot. Email Insights is an internal, human-in-the-loop concierge workflow: staff collect permissioned evidence, run the agent, qualify its output, and explicitly deliver one experiment or a quiet-week notice. The lifecycle lead never needs an Email Insights account or dashboard.

## 1. Local setup and AI credentials

Follow the repository setup in the [README](../../README.md), then start the app with `bin/dev`.

The weekly analyzer currently uses Anthropic Claude. Configure `llm.anthropic` in Rails encrypted credentials or set `ANTHROPIC_API_KEY`. The shared AI layer also accepts `llm.openai` or `OPENAI_API_KEY` for OpenAI-backed capabilities.

```bash
bin/rails credentials:edit -e development
bin/validate_setup
bin/dev
```

Never commit API keys. Use development keys locally and environment-specific encrypted credentials in deployed environments.

## 2. Staff sign-in and pilot onboarding

Sign in as a staff admin, open `/admin/pilot_profiles`, and select the account. Complete the lifecycle lead email, active lifecycle flows, current priorities, constraints, and preferred metrics. These fields are the customer context the agent uses to judge relevance; do not include credentials, raw customer lists, or unnecessary personal data.

Mark commercial signals only after a concrete customer action:

- `paid_or_budgeted`: payment, deposit, or explicit approved pilot budget.
- `asked_to_continue`: an explicit request to extend the service.

## 3. Build the watchlist

Maintain five to ten active competitor programs per pilot account. Fewer than five leaves the profile unready for analysis; more than ten exceeds the pilot contract. Each program must have a documented, approved collection basis.

Keep the watchlist account-specific. Do not reuse one customer's sources or private context for another account.

## 4. Collect only permissioned evidence

Accepted collection methods are the choices shown in the evidence form, such as customer forwards, approved research inboxes, licensed archives, and manual captures from approved sources. Record the source URL, capture time, concise observation, and comparison URL when the signal depends on a change.

Never:

- automate competitor signups;
- bypass CAPTCHAs, rate limits, or anti-abuse controls;
- scrape gated or authenticated content without permission;
- fabricate a source or timestamp;
- upload customer secrets or raw audience data;
- retain evidence beyond its agreed basis.

The MVP stores source references and observations; it does not fetch the supplied URLs.

## 5. Prepare and analyze the weekly snapshot

From the pilot profile, choose **New weekly review**. Set the week and select only the evidence that belongs in that immutable decision snapshot. Confirm comparisons and timestamps before creating the review.

Choose **Run analysis** once. The background job sends account context and the selected evidence to the configured model, validates the structured result, and preserves the run record. Refresh the review after the job finishes. A failed run must be inspected and safely retried; do not manually paste an uncited recommendation around the validator.

## 6. Apply the score rubric and quiet-week rule

The agent scores evidence, novelty, and customer relevance independently:

- `0` — missing or unsupported;
- `1` — plausible but limited, generic, or weakly specific;
- `2` — strong, specific, and grounded in the snapshot.

Only the highest-ranked candidate that clears every required threshold may be qualified. If no candidate clears the bar, record and deliver the explicit no-recommendation result. A quiet week is a valid product outcome; never lower a score or manufacture an experiment to maintain cadence.

## 7. Complete mandatory human qualification

Before choosing **Qualify outcome**, a staff reviewer must verify every item below:

- [ ] Every source is permissioned for this account and pilot.
- [ ] Every cited evidence ID belongs to this weekly snapshot.
- [ ] Source links, capture timestamps, and required comparisons are present.
- [ ] Observed facts and inferred meaning are clearly separated.
- [ ] A plausible alternative explanation is stated where interpretation is uncertain.
- [ ] There are no claims about competitor opens, clicks, revenue, conversion, causal lift, or other unsupported performance.
- [ ] The proposal changes exactly one bounded variable.
- [ ] Audience, trigger, exclusions, primary metric, guardrails, duration or sample rule, and kill condition are complete.
- [ ] Customer-specific relevance is supported by the supplied profile, without inventing owned performance data.
- [ ] The outgoing email contains no customer secrets or unnecessary personal data.

Reject or rerun analysis when any item fails. Human qualification is the release gate; model completion is not approval to send.

## 8. Confirm delivery explicitly

After qualification, review the rendered experiment or quiet-week content and select **Send recommendation**. The confirmation dialog names the lifecycle lead email; verify it before accepting. Delivery is idempotent for each review and sequence, so do not work around a blocked duplicate by editing the database.

In development, delivery uses Letter Opener. Inspect the actual multipart message at `/letter_opener` and confirm links, evidence, plain-text rendering, and the absence of sign-in or dashboard instructions. Production delivery must remain an explicit staff action.

## 9. Capture the customer's reply

The MVP does not parse inbound mail. Staff read the lifecycle lead's reply and record it on the weekly review:

- **Approve** — the team accepts the proposal for planning. Record review time and whether the evidence made it new or meaningfully reframed.
- **Improve** — the evidence is useful, but one allowed field needs revision. Preserve the request verbatim where practical.
- **Pass** — the proposal closes. Select the structured reason and add concise context when useful.

Measure review seconds from opening the recommendation to a decision. Do not backfill a favorable number.

## 10. Handle one constrained revision

An Improve decision permits one revision of the audience, metric, timing, or hypothesis. Keep the original candidate and evidence unchanged, edit only the requested field, qualify the revision, and send sequence two. Then capture the final Approve or Pass decision.

Do not use revision as a second analysis cycle, add new uncited evidence, or silently replace the original recommendation. If the requested change exceeds the allowlist, close the review and consider it in a later weekly snapshot.

## 11. Create the artifact and record results

Approve creates a source-preserving experiment brief. Download its Markdown from the weekly review and place it in the customer's agreed planning system within seven days. Record the destination or handoff state in the review.

When the customer later supplies a result, record their statement and operator notes without inferring lift or causality. Update `paid_or_budgeted` and `asked_to_continue` only from concrete commercial behavior.

## 12. Evaluate the pilot

Open `/admin/weekly_reviews/pilot_report` after five target accounts have completed two weekly cycles. Quiet weeks remain in the ten customer-week denominator.

- **Proceed** — all behavioral, handoff, usability, and commercial gates pass.
- **Reframe** — no hard stop fired, but one or more proceed gates missed. Read every failed-gate reason before proposing a different wedge.
- **Stop** — a hard stop fired: fewer than three terminal approvals after the allowed Improve opportunity, zero experiment briefs, or zero concrete budget actions.

The report's verdict is the pilot decision. Email opens, page views, and other engagement proxies do not override it.

## 13. Export, deletion, and retention review

There is no customer self-service export in the concierge MVP. For an authorized export request, identify the account, verify requester authority, and export only that account's pilot profile, competitor programs, evidence records, weekly reviews, candidates, decisions, revisions, briefs, outcomes, and delivery metadata through an audited administrative procedure. Preserve source URLs and timestamps; exclude other accounts and application secrets. Record who performed the export and when.

For deletion, first preserve any legally required audit record, remove or reassign account users, then use the admin account deletion action. The account model deliberately refuses deletion while users remain and cascades the account-scoped Email Insights records only after that safeguard is satisfied. Take a recoverable backup before destructive production work and verify the account ID and name twice.

At least weekly during the pilot, review `retained_until` on evidence items. Delete expired evidence through the account-scoped admin evidence action unless an approved extension exists. Withdrawal from the pilot stops new collection immediately and triggers the same export, retention, and deletion review.
