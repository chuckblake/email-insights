---
title: Email Insights Monday Experiment MVP - Plan
type: feat
date: 2026-08-07
topic: email-insights-monday-experiment-mvp
artifact_contract: ce-unified-plan/v1
artifact_readiness: requirements-only
product_contract_source: ce-brainstorm
execution: code
---

# Email Insights Monday Experiment MVP - Plan

## Goal Capsule

- **Objective:** Define and validate the smallest Email Insights experience that can cause an in-house ecommerce lifecycle team to approve one previously unidentified, evidence-backed experiment per week.
- **Product authority:** Chuck owns user, positioning, and scope decisions. This plan owns the concierge decision loop; the broader automated intelligence platform is not active scope.
- **Open blockers:** No blocker prevents planning the concierge MVP. Automated collection remains blocked on pilot evidence and legal review.

---

## Product Contract

### Summary

Email Insights will deliver one source-preserving, customer-specific experiment brief when a competitor signal clears evidence, novelty, and relevance thresholds.
The in-house lifecycle lead will approve, improve, or pass on the recommendation through a weekly email decision loop.

### Problem Frame

Lifecycle marketers already collect competitor emails through research inboxes, swipe files, archives, and monitoring products.
Those tools preserve examples but leave two hard transitions to the marketer: detecting a meaningful program-level signal and converting it into a test that fits the team's own lifecycle program.

Weekly competitor reports are becoming common, while ESP agents increasingly analyze owned performance and generate campaign content.
Email Insights needs to own the trusted outside-in bridge from cited market evidence to a human-approved experiment rather than become another gallery, report, or sender.

### Key Decisions

- **Optimize for the in-house lifecycle lead.** (session-settled: user-approved — chosen over the competitive-intelligence analyst as primary: the lifecycle lead closes the loop from evidence to experiment) Governs R1, R2.
- **Measure approved experiments.** (session-settled: user-directed — chosen over faster research answers and faster change alerts: approval measures a changed decision) Governs R21, R22.
- **Deliver one decision-ready brief.** (session-settled: user-approved — chosen over a multi-item weekly report, alert-only product, and on-demand analyst: one recommendation reduces choice and creates a decision) Governs R5, R6, R7, R11, R14.
- **Validate the decision loop before the platform.** (session-settled: user-approved — chosen over building collection automation and product surfaces first: concierge delivery tests the load-bearing behavior directly) Governs R19, R20, R21.
- **Trust outranks output cadence.** A quiet week is preferable to a forced recommendation. Governs R6, R8, R9.

### Actors

- A1. **In-house ecommerce lifecycle lead:** Primary user who supplies program context and decides whether an experiment enters planning.
- A2. **Email Insights service:** Human-assisted agent that monitors approved evidence, ranks candidates, and produces the weekly brief.
- A3. **Competitive-intelligence or brand analyst:** Secondary consumer who may forward or reuse the cited evidence without controlling the primary workflow.

### Requirements

**User and recurring experience**

- R1. The MVP must optimize its workflow and language for an in-house ecommerce lifecycle lead who can move an approved idea into a real testing process.
- R2. The MVP must keep each brief forwardable and source-preserving for a secondary competitive-intelligence or brand analyst without adding a separate analyst workflow.
- R3. Each pilot team must define a permissioned watchlist of 5–10 competitor email programs.
- R4. The service must require a lightweight map of each pilot team's active lifecycle flows, current priorities, test constraints, and preferred success metrics before ranking a customer-specific candidate.
- R5. The service must evaluate the watchlist during a weekly decision window for material changes, repeated cross-brand patterns, and evidence-backed gaps relative to the customer's own program.
- R6. Each weekly decision window must produce one outcome: the highest-ranked candidate that clears evidence, novelty, and customer-relevance thresholds or an explicit no-recommendation result.
- R7. The MVP must deliver the recommendation as a plain email that a user can review and decide on without visiting another product surface.

**Evidence and trust**

- R8. Every recommendation must link to the source emails, captured timestamps, and the comparison that caused the signal to surface.
- R9. Every recommendation must separate observed facts from inferred meaning, state confidence, and name a plausible alternative explanation when the interpretation is uncertain.
- R10. The MVP must not claim or estimate competitor opens, clicks, revenue, conversions, causal lift, or other performance that the permitted evidence cannot establish.

**Experiment card**

- R11. The card must state the affected lifecycle stage, customer-specific relevance, test hypothesis, audience, trigger, one bounded change, exclusions, primary metric, guardrails, duration or sample rule, and kill condition.
- R12. The card must ask the customer to supply any expected effect that depends on owned performance data rather than inventing an external benchmark.
- R13. Candidate ranking should prefer experiments that create reusable lifecycle learning over one-off creative imitation when evidence and customer relevance are otherwise comparable.

**Decision and learning loop**

- R14. The user must respond with one of three top-level decisions: Approve, Improve, or Pass.
- R15. Approve must create or feed the team's existing planning artifact, such as an experiment brief, ticket, or ESP draft, without requiring autonomous execution.
- R16. Improve must preserve the original evidence while letting the user request missing context or change the audience, metric, timing, or hypothesis.
- R17. Pass must capture a structured reason such as irrelevant, already tested, low confidence, no capacity, or strategically wrong.
- R18. The service must retain the proposal, decision, reason, downstream artifact, and eventual test outcome when the customer provides it so future recommendations can avoid repetition and improve relevance.

**Concierge and compliance boundaries**

- R19. The pilot may use manual collection, analysis, and editorial review wherever automation is not required to test the user-facing decision loop.
- R20. Collection must use approved, permissioned sources and must not automate signups, defeat anti-abuse controls, scrape gated content, or exceed the agreed retention basis.

**Validation contract**

- R21. The concierge pilot must include five target teams and two weekly cycles, producing ten customer-weeks that each end with a qualified card or an explicit no-recommendation outcome.
- R22. The behavioral bar is at least 6 of 10 customer-weeks producing a card that is approved or improved toward approval, with at least 3 of 5 teams approving a card in both weeks and at least half of approved cards judged new or materially reframed by the supplied evidence.
- R23. The handoff bar is at least half of approved cards creating a ticket, experiment document, or ESP draft within seven days.
- R24. The usability bar is median review-to-decision under five minutes, with ten minutes as the hard ceiling for any card intended to be concise.
- R25. The commercial bar is at least 2 of 5 teams paying, placing a deposit, or obtaining explicit pilot budget, with at least 3 of 5 asking to continue.
- R26. The proactive weekly wedge must be stopped or reframed if fewer than 3 of 10 customer-weeks reach approval after one improvement opportunity, no team advances a card into planning, or no participant takes a concrete budget action.

### Key Flows

```mermaid
flowchart TB
  A[Permissioned competitor evidence] --> B[Detect changes and patterns]
  C[Customer lifecycle context] --> D[Rank relevant experiment candidates]
  B --> D
  D --> E{Candidate clears threshold?}
  E -->|No| F[Report no recommendation]
  E -->|Yes| G[Deliver one cited experiment card]
  G --> H{Lifecycle lead decision}
  H -->|Approve| I[Create planning artifact]
  H -->|Improve| J[Revise with evidence preserved]
  H -->|Pass| K[Capture reason]
  I --> L[Capture test outcome when available]
  J --> D
  K --> D
  L --> D
```

- F1. **Pilot setup**
  - **Trigger:** A1 joins the concierge pilot.
  - **Actors:** A1, A2
  - **Steps:** A1 supplies the approved watchlist and owned-program context required by R3 and R4; A2 confirms that the evidence sources satisfy R20.
  - **Outcome:** The service has enough context to rank customer-specific experiment candidates.
- F2. **Weekly candidate evaluation**
  - **Trigger:** The weekly decision window begins.
  - **Actors:** A2
  - **Steps:** A2 evaluates permitted evidence, applies R5, and ranks candidates under R6, R9, and R13.
  - **Outcome:** A2 delivers one card under R7 and R11 or reports that no candidate cleared the bar.
- F3. **Human decision**
  - **Trigger:** A1 receives the weekly email.
  - **Actors:** A1, A2
  - **Steps:** A1 chooses Approve, Improve, or Pass under R14; A2 follows R15, R16, or R17 for the selected path.
  - **Outcome:** The card advances, improves, or closes with a reason.
- F4. **Learning return**
  - **Trigger:** An approved experiment produces a planning artifact or result.
  - **Actors:** A1, A2
  - **Steps:** A2 records the downstream artifact and any customer-provided outcome under R18.
  - **Outcome:** Future ranking can account for prior proposals, decisions, and learnings.

### Acceptance Examples

- AE1. **Covers R5, R6, R8, R11.**
  - **Given:** Two approved competitors introduce the same lifecycle mechanism and the customer's mapped program has a relevant gap.
  - **When:** The evidence, novelty, and relevance thresholds are met.
  - **Then:** The service delivers one card with source emails, the comparison, customer relevance, and a bounded experiment.
- AE2. **Covers R6.**
  - **Given:** The watchlist contains only repeated seasonal creative and cosmetic changes already known to the customer.
  - **When:** No candidate clears the weekly threshold.
  - **Then:** The service reports that no recommendation cleared the bar and does not manufacture an experiment.
- AE3. **Covers R9, R10.**
  - **Given:** A competitor increases promotional cadence.
  - **When:** The service explains the change.
  - **Then:** It reports the observed cadence and labels strategic meaning as inference without claiming list fatigue, margin pressure, or performance lift as fact.
- AE4. **Covers R14, R15.**
  - **Given:** A1 considers the card specific, novel, and feasible.
  - **When:** A1 chooses Approve.
  - **Then:** The recommendation enters the team's existing planning process and remains linked to its source evidence.
- AE5. **Covers R14, R16.**
  - **Given:** The evidence is useful but the proposed audience is wrong.
  - **When:** A1 chooses Improve and supplies the correct audience.
  - **Then:** A2 revises the hypothesis without replacing or obscuring the original evidence.
- AE6. **Covers R14, R17, R18.**
  - **Given:** The team has already tested the proposed idea.
  - **When:** A1 chooses Pass with the reason `already tested`.
  - **Then:** The service records the reason and avoids presenting the same idea as novel in a later cycle.
- AE7. **Covers R4, R6.**
  - **Given:** The customer has not supplied enough owned-program context to establish relevance.
  - **When:** A candidate competitor change appears.
  - **Then:** The service requests the missing context instead of issuing a customer-specific recommendation.
- AE8. **Covers R19, R20.**
  - **Given:** A competitor program cannot be observed through an approved source.
  - **When:** A2 prepares the weekly analysis.
  - **Then:** The program is omitted from evidence gathering rather than accessed through automated signup or evasion.

### Success Criteria

- **Behavior:** R22 passes.
- **Handoff:** R23 passes, demonstrating that approval changed a real planning artifact rather than ending at the email.
- **Usability:** R24 passes without users asking for a dashboard to understand the card.
- **Commercial:** R25 passes through concrete budget behavior rather than verbal enthusiasm.
- **Stop discipline:** R26 is enforced if the wedge fails; added coverage or automation does not substitute for a failed decision loop.

<!-- ce-section: work-relationships -->
### How This Work Fits Together

This plan owns the concierge Monday Experiment decision loop and its validation.
The surrounding Email Insights platform remains the current product hypothesis, not a committed roadmap.

- **Automated permissioned collection**
  - Depends on the decision loop passing R22–R25 and on legal review.
- **Automated change detection and ranking**
  - Enables scale after manual candidate selection demonstrates repeatable judgment.
- **Archive, dashboard, and on-demand analyst**
  - Can proceed independently after the proactive wedge proves demand; they are not required for this pilot.
- **Task-system and ESP integrations**
  - Extend the R15 handoff after the team proves which destination matters.
- **Category discovery and broad benchmarks**
  - Remain a separate future product area from the fixed-watchlist decision loop.

### Scope Boundaries

**Deferred for later**

- Automated collection, parsing, change detection, and ranking
- Slack delivery and task-system or ESP integrations
- Searchable archive, dashboard, and on-demand analyst chat
- Category discovery, cross-customer benchmarks, and broad catalog coverage
- Automated result ingestion from the customer's ESP

**Outside this product's identity**

- A disposable inbox with summaries or a generic swipe-file gallery
- An owned-ESP analytics or deliverability product
- Autonomous campaign generation, approval, or sending
- Competitor performance estimates presented as observed facts
- Automated signups, CAPTCHA defeat, anti-abuse evasion, gated scraping, or unsupported retention

### Dependencies and Assumptions

- The target team already has a recurring testing or lifecycle-optimization process capable of accepting an approved idea.
- The target team will provide enough owned-program context to make relevance judgments without exposing unnecessary customer data.
- Five to ten approved competitor sources will produce sufficient evidence to test the decision loop over two weeks.
- A human analyst can apply the initial materiality and relevance judgment consistently enough for concierge validation.
- Legal review is required before collection automation or panel expansion, but not before using customer-approved evidence in the manual pilot.

### Outstanding Questions

**Resolve Before Planning**

- None.

**Deferred to Planning**

- Define the initial editorial rubric for evidence, novelty, materiality, and customer relevance while preserving R6 and R9.
- Select the simplest email and reply-capture workflow that satisfies R7 and R14–R18.
- Choose the customer's existing planning artifact used for the R15 handoff during each pilot setup.

### Sources and Research

- `research/2026-08-07-email-insights-minimum-experience-research.md`
- `research/2026-08-07-email-insights-dual-research-synthesis.md`
