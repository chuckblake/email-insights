# Email Insights: Dual-Research Synthesis

**Date:** August 7, 2026
**Inputs:** Last30Days MVP memo and independent web-research memo

## Verdict

The two research passes independently converge on the same MVP:

> Deliver one source-preserving, customer-specific experiment brief when a material competitor signal clears a relevance threshold, and ask the in-house lifecycle lead to approve, improve, or pass.

This is stronger than either “weekly report” or “material-change alert” alone. The product should create a weekly decision window, but it should not manufacture a recommendation when no candidate is worthy.

The agreement is meaningful because the studies used different evidence mixes. Last30Days searched a broad, recent social and builder corpus; the independent pass used current product pages, concrete product samples, practitioner communities, and experimentation guidance.

## Where the studies agree

| Decision | Shared conclusion |
| --- | --- |
| Primary user | In-house ecommerce lifecycle lead |
| Secondary user | Competitive-intelligence or brand analyst consuming shareable evidence |
| Product job | Turn outside-in email evidence into a customer-specific test decision |
| Primary artifact | One concise, cited experiment brief |
| Delivery | Push to email or Slack; no dashboard required |
| Trigger | Material watchlist change, repeated pattern, or owned-program gap supported by evidence |
| Human role | Approve, revise, park/pass, or reject |
| Trust rule | Separate observed fact from inference; never claim competitor opens, clicks, revenue, or causal lift |
| Customer context | Own lifecycle map, priorities, constraints, and metrics are required for relevance |
| Deferred product | Archive UI, broad catalog, chatbot, generic scoring, autonomous execution, and campaign generation |
| Validation | Two-week concierge pilot with real decisions and paid continuation as the test |
| Main uncertainty | No current evidence proves weekly causality, retention, or willingness to pay |

## What Last30Days uniquely contributed

1. **Stricter material-change framing.** It sharpens the trigger around a meaningful before/after change and explicitly suppresses one-off cosmetic variation.
2. **Decision mechanics.** It adds `Park` and `Needs context`, plus an explicit decision deadline and handoff to a ticket, experiment document, or ESP draft.
3. **Experiment safeguards.** It includes audience exclusions, duration/sample rules, guardrails, and kill conditions in the approval artifact.
4. **Broader recency scan.** It found current X and GitHub artifacts that support recurring email-ready intelligence, while correctly labeling them adjacent rather than buyer proof.
5. **Funnel instrumentation.** It distinguishes a brief being read from a brief producing a concrete planning artifact within seven days.

## What the independent pass uniquely contributed

1. **A sharper downstream pain signal.** A CRM practitioner described the bottleneck as converting excess ideas into hypotheses with a segment, trigger, metric, and expected effect—not merely finding inspiration.
2. **Commodity evidence.** SendRadar, Recomio, Rival Radar, MailCharts, and adjacent CI tools already sell weekly briefings, making that format delivery infrastructure rather than the wedge.
3. **Visible trust failure.** Current product samples sometimes leap from observable sends to unsupported performance or strategic claims. This supports an explicit `Observed / Inferred / Relevant / Testable` structure.
4. **Compounding lifecycle focus.** Practitioner evidence favors durable flow and lifecycle improvements over disposable campaign tweaks.
5. **Decision history as moat.** The long-term proprietary asset is the chain from signal to proposal to human decision to completed test and result, not the raw archive alone.

## Apparent differences and reconciliation

### Weekly cadence versus material events

Last30Days recommends a weekly decision request driven by material changes. The independent pass warns that forcing weekly output can destroy trust.

**Resolution:** Keep a weekly review window, not a weekly content quota. Deliver one candidate only when it clears evidence, novelty, and customer-relevance thresholds. On a quiet week, report that no recommendation cleared the bar. The product goal remains one approved experiment per week, but trust outranks quota compliance.

### One recommendation versus alternates

Last30Days allows up to two alternates; the independent memo exposes alternatives only on demand.

**Resolution:** Lead with one candidate. Offer “show alternatives” after the primary decision so the initial experience does not recreate choice overload.

### Approval vocabulary

The memos collectively propose Approve, Reject, Park, Needs context, Revise, Already tested, and Pass.

**Resolution:** The MVP uses three top-level responses:

- **Approve** — advance it into the real planning process.
- **Improve** — request changes or more context.
- **Pass** — capture a reason such as irrelevant, already tested, low confidence, no capacity, or strategically wrong.

This preserves learning without presenting seven competing buttons.

### Validation thresholds

The independent memo asks three of five participants to pay or deposit; Last30Days asks for at least one concrete paid commitment. Median decision-time targets differ between five and ten minutes.

**Resolution:** Use staged thresholds:

- **Behavioral bar:** at least 6 of 10 cards are approved or improved toward approval.
- **Consistency bar:** at least 3 of 5 teams approve a card in both weeks.
- **Handoff bar:** at least half of approved cards create a ticket, experiment document, or ESP draft within seven days.
- **Usability bar:** median review-to-decision is under five minutes; ten minutes is the hard ceiling.
- **Commercial bar:** at least 2 of 5 teams pay, deposit, or obtain explicit pilot budget; at least 3 ask to continue.

## Reconciled MVP

### Working name: The Monday Experiment

The service monitors 5–10 approved competitor programs per customer. Each week it evaluates changes and patterns against the customer's own lifecycle program and current priorities. When one candidate clears the threshold, it delivers a single experiment card by email or Slack.

The card contains:

1. **Observed signal** — source emails, timestamps, and before/after comparison.
2. **Inference** — possible meaning, confidence, and plausible alternative explanation.
3. **Customer relevance** — affected lifecycle stage, current gap, and why this customer should care.
4. **Test hypothesis** — audience, trigger, one bounded change, expected mechanism, and exclusions.
5. **Measurement** — customer-owned primary metric, guardrails, duration/sample rule, and kill condition.
6. **Decision** — Approve, Improve, or Pass.

Approval should create or feed the team's existing planning artifact. Autonomous campaign generation and sending remain outside the MVP.

## Deliberately smaller challenger

Run the product as a concierge email service before building software:

- Five lifecycle teams
- Five to ten competitors each
- Two weekly cycles
- Manual collection and analyst review
- One plain-email experiment card
- Reply with Approve, Improve, or Pass

The pilot tests the artifact and decision loop. It does not require automated collection, change detection, a dashboard, chat, benchmarks, or integrations.

## What remains unproven

- Whether worthy competitor-derived hypotheses occur weekly
- Whether teams will share enough owned-program context
- Whether the cards introduce genuinely new ideas rather than repackage planned work
- Whether approved cards advance into real tests
- Whether the evidence boundary is sufficient without competitor performance data
- Whether customers will pay for the recurring decision loop

No additional feature work can answer these questions as efficiently as the concierge pilot.
