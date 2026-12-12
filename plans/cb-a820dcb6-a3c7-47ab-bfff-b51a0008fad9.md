---
title: "EMA-10: Reserve journey tracking addresses permanently"
status: planned
priority: p2
created: 2026-12-12
effort: medium
tags: [journeys, data, migrations]
---

# EMA-10: Reserve journey tracking addresses permanently

## Goal

Every issued tracking address stays reserved for ever as a digest-only row, also after profile/report deletion and withdrawal. `JourneyProfile.provision!` allocates through a collision-safe, bounded retry. The acceptance criteria in EMA-10 are the contract; this plan does not restate them.

## Lane

Requested escalation light → full: the change adds a migration with a data backfill and a new permanent table (`gate_policy.lanes.full_areas` lists `data`, `migrations`).

## File map

| Path | State | Change |
| --- | --- | --- |
| `app/models/journey_address_reservation.rb` | new | Minimal model: `validates :address_digest, presence: true`. No associations, callbacks or ownership. |
| `db/migrate/20261212220000_create_journey_address_reservations.rb` | new | `up` creates the table and calls `backfill`; public `backfill`; `down` raises `ActiveRecord::IrreversibleMigration` as its first statement. |
| `db/schema.rb` | edit (by the work role; no `runner.migrate_command`) | Version `2026_12_12_220000`; add `journey_address_reservations` before `journey_events`: `t.string "address_digest", null: false` and unique index `index_journey_address_reservations_on_address_digest`. No timestamps, no foreign keys. |
| `app/models/journey_profile.rb` | edit | `draw_address(domain)`, `MAX_ADDRESS_DRAWS = 100`, transactional `provision!`. |
| `spec/models/journey_profile_spec.rb` | new | Allocation, concurrency, rollback and migration coverage (below). |
| `docs/email-insights/publication.md` | edit | Reservation lifetime and bounded allocation failure. |

Not changed: `app/controllers/api/v1/journeys_controller.rb` (its `rescue_from` already maps `Conflict` → 409 and `RecordInvalid` → 422), `spec/requests/journey_publication_spec.rb`, fixtures, seeds, `spec/rails_helper.rb`, `spec/support/**`, gate files. `spec/derived_from_ac/ema_10_acceptance_spec.rb` belongs to the test author.

## Design

Migration (`ActiveRecord::Migration[8.2]`, default DDL transaction so a backfill failure rolls the table back):

```ruby
def up
  create_table :journey_address_reservations do |t|
    t.string :address_digest, null: false
    t.index :address_digest, unique: true
  end
  backfill
end

def backfill
  execute <<~SQL
    INSERT INTO journey_address_reservations (address_digest)
    SELECT DISTINCT address_digest FROM journey_profiles
    ON CONFLICT (address_digest) DO NOTHING
  SQL
end
```

Table names stay unqualified (the migration spec depends on it). No app model is referenced from the migration.

`JourneyProfile.provision!(report, label)` — order of operations:

1. Domain check, unchanged (`Set JOURNEY_INBOUND_DOMAIN`), before any lock.
2. `report.with_lock`: raise `Conflict, "Reopen the issue first"` unless collecting.
3. Validate the label once before any draw (`valid?` on an unsaved profile, raise `ActiveRecord::RecordInvalid`); no reservation exists yet, so label failures never retry and never write.
4. Up to `MAX_ADDRESS_DRAWS` attempts. Each attempt: `address = draw_address(domain)`; inside `transaction(requires_new: true)` insert the reservation row first (`JourneyAddressReservation.create!`), then the profile row with a plain `INSERT` (`save!`); return `[profile, address]`.
5. Rescue `ActiveRecord::RecordNotUnique` outside the savepoint block and retry only when the violated constraint is `index_journey_address_reservations_on_address_digest` or `index_journey_profiles_on_address_digest` (read the PostgreSQL constraint name from `e.cause`, not a loose message match). Anything else — including `index_journey_profiles_on_journey_report_id_and_label` — re-raises and the `with_lock` transaction rolls back both writes.
6. After 100 collisions raise `Conflict, "Could not allocate a tracking address. Try again."`. Never put a candidate address in an error message or log line.

`draw_address(domain)` returns `"ei-#{SecureRandom.hex(16)}@#{domain}"` (EMA-12 later changes only this default). No `after_create` on `JourneyProfile`: direct `profiles.create!` (request-spec fixtures, synthetic legacy rows) writes no reservation; the live profile unique index covers those digests in step 5, and the rolled-back savepoint removes the attempt's reservation. Use a fresh unsaved profile object per attempt (or reset it) so the returned profile is `persisted?` and no failed instance stays in `report.profiles`.

## Acceptance test interfaces

- `JourneyProfile.provision!(report, label)` → `[JourneyProfile (persisted), String address]`; `profile.address_digest == JourneyProfile.digest(address)`; exactly one `JourneyAddressReservation` with that digest.
- `JourneyProfile.draw_address(domain)` → `String` full candidate `local@domain`; called once per attempt with the stripped/lowercased `JOURNEY_INBOUND_DOMAIN`. Stub it (`allow(JourneyProfile).to receive(:draw_address)`); never assert its default format. 100 colliding draws = exactly 100 calls; a non-collision failure = exactly 1 call.
- `JourneyProfile.digest(address)` → SHA-256 hex of `address.strip.downcase` (unchanged).
- `JourneyAddressReservation` — ActiveRecord model, table `journey_address_reservations`, columns `id`, `address_digest` (NOT NULL, unique index) only. `JourneyAddressReservation.create!(address_digest:)` and `.exists?(address_digest:)`/`.count` work.
- Errors: `ActiveRecord::RecordInvalid` (label), `JourneyReport::Conflict` with `Reopen the issue first`, `Set JOURNEY_INBOUND_DOMAIN`, or exactly `Could not allocate a tracking address. Try again.`.
- Write order inside one attempt: reservation row, then a real `INSERT INTO journey_profiles`. Inject the non-collision failure at the database, not with `allow_any_instance_of`: inside the example's transaction create a `BEFORE INSERT` trigger on `journey_profiles` that raises only for one marker label; expect `ActiveRecord::StatementInvalid` (not `RecordNotUnique`), unchanged counts, one draw, then a successful `provision!` of the same stubbed candidate with another label.
- Unrelated uniqueness violation (retry classification): duplicate labels stop at prevalidation, so inject the label-index violation at the database after the reservation insert. Inside the example's transaction create a `BEFORE INSERT` trigger on `journey_profiles` that, only for one marker label, runs `RAISE EXCEPTION 'synthetic label conflict' USING ERRCODE = 'unique_violation', CONSTRAINT = 'index_journey_profiles_on_journey_report_id_and_label'`. Rails maps `unique_violation` to `ActiveRecord::RecordNotUnique`, and `e.cause.result.error_field(PG::PG_DIAG_CONSTRAINT_NAME)` carries the label constraint name. Expect `ActiveRecord::RecordNotUnique` to propagate, exactly one `draw_address` call, unchanged profile/reservation counts and no reservation for the candidate digest; then drop the trigger (or use another label) and a `provision!` of the same stubbed candidate succeeds with one matching reservation. A blanket `RecordNotUnique` retry fails this example (it draws again and hits 100 calls or returns a profile).
- Migration: `require Rails.root.join("db/migrate/20261212220000_create_journey_address_reservations.rb")`; class `CreateJourneyAddressReservations`; `#migrate(:up)` / `#up`, public `#backfill` (repeatable, adds nothing the second time), `#migrate(:down)` / `#down` raises `ActiveRecord::IrreversibleMigration` and drops nothing. Wrap calls in `ActiveRecord::Migration.suppress_messages`.

## Implementation units

1. **Schema and model** — migration, `db/schema.rb` edit (version + table, alphabetical position), reservation model. The suite's `db:test:prepare` loads the schema; the migration file must exist with the same version so `maintain_test_schema!` sees nothing pending.
2. **Provisioning** — `draw_address`, `MAX_ADDRESS_DRAWS`, `provision!` as designed.
3. **Model spec** `spec/models/journey_profile_spec.rb` (`fixtures :accounts, :users`; set and restore `JOURNEY_INBOUND_DOMAIN` in an `around`, as `spec/requests/journey_publication_spec.rb:27-35` does; relative count assertions with `change`, never absolute counts):
   - Happy path; label failures (blank, 41 characters, email-bearing, duplicate within report) and non-collecting report, each with unchanged profile/reservation counts.
   - Collision recovery, single connection: stubbed draws `[taken, fresh]` where `taken` is (a) an existing reservation, (b) a live direct-created profile digest with no reservation; result uses `fresh`, one new reservation, none left for the rolled-back attempt in (b).
   - Lifetime: reservation survives profile destroy, report destroy and `withdraw!`; forcing the old candidate is skipped. Synthetic pre-migration manual address: direct-created profile (digest only) → `CreateJourneyAddressReservations.new.backfill` on the suite schema → destroy profile → candidate still skipped.
   - 100 colliding draws, the injected non-uniqueness trigger failure and the injected label-constraint `unique_violation` trigger, as in the interfaces section.
   - Concurrency, in a nested group with `self.use_transactional_tests = false`: commit two collecting reports (different slugs/weeks); two threads, each in `ActiveRecord::Base.connection_pool.with_connection`; a thread-safe `draw_address` stub gives each thread the same first candidate and holds both at a `Concurrent::CyclicBarrier` (with timeout) until both have drawn, then gives distinct candidates. Assert distinct addresses and one matching reservation per profile. Join threads with a timeout. Cleanup in `ensure`/`after`, local to the group: destroy the two reports and the reservation records this example created, record by record (no `destroy_all`/`delete_all`, no table truncation, no harness change).
   - Real migration: inside the example's transaction run `CREATE SCHEMA` with a unique name, `SET LOCAL search_path TO <schema>, public`, and `CREATE TABLE <schema>.journey_reports|journey_profiles|journey_events (LIKE public.<t> INCLUDING DEFAULTS)`. Insert collecting and withdrawn reports, profiles and events with raw SQL. Snapshot profile/event rows, run `migrate(:up)`, and assert: reservation digests equal the distinct profile digests, snapshots unchanged, second `backfill` adds no row, a pre-existing reservation is kept without error, `migrate(:down)` raises `ActiveRecord::IrreversibleMigration` and the rows remain. Use raw SQL (`select_all`/`select_value`), not app models, while the search path is changed (prepared-statement and schema-cache safety). The transaction rollback removes the schema and the search path; `public.journey_address_reservations` is never dropped.
4. **Docs** — `docs/email-insights/publication.md`: in "Evidence handling and limitations" (and the `/journeys/:id/profile` row or `withdraw` bullet where it fits) state that an issued address digest stays reserved after profile/report deletion and withdrawal, that reservations hold only the digest, that deleted pre-migration addresses cannot be reconstructed, that the migration is not reversible, and that provisioning returns 409 `Could not allocate a tracking address. Try again.` after 100 colliding draws (retry the request). Add `spec/models/journey_profile_spec.rb` to the Verification command.

## Data integrity

Reservation insert (provisioning):
Locking: `JourneyReport` row lock (`with_lock`) plus the unique index on `journey_address_reservations.address_digest`; each attempt runs in a savepoint; a concurrent inserter of the same digest waits on the index and then gets a uniqueness violation.
Rerun: a second `provision!` draws a new address; an existing reservation is never updated or deleted.
Partial failure: any failure after the reservation insert rolls it back with the profile (savepoint for collisions, the `with_lock` transaction otherwise); the candidate stays unissued and free. No job or message is enqueued.
Concurrent edit: first committed digest wins; the loser redraws. `withdraw!` winning the report lock first makes provisioning raise `Reopen the issue first` with no write.

Profile insert (provisioning):
Locking: same transaction and savepoint; unique indexes on `address_digest` and `[journey_report_id, label]`.
Rerun: same report and label → `RecordInvalid`, nothing written.
Partial failure: rolled back together with its reservation; non-collision errors propagate without retry.
Concurrent edit: report lock serializes same-report provisioning and withdrawal; a live profile digest without a reservation blocks reuse through the profile index.

Migration backfill:
Locking: one `INSERT … SELECT DISTINCT … ON CONFLICT (address_digest) DO NOTHING` inside the migration's DDL transaction.
Rerun: idempotent; existing reservations win; adds nothing.
Partial failure: the transaction rolls back table and rows; rerun the migration. `down` raises before any delete; code rollback keeps the table.
Concurrent edit: reads `journey_profiles` only; never writes profiles or events. A profile committed by old code after the backfill statement and before the new code is live is not reserved until deleted-proofed by its live digest index; accepted (app is not live, per EMA-1 background), and rerunning `backfill` reserves it.

## Risks

- `SET LOCAL search_path` with cached prepared statements: mitigated by raw SQL only inside the isolated schema and by transaction rollback.
- Non-transactional concurrency group can leak committed rows on failure: mitigated by `ensure` cleanup of exactly the created records and thread joins with timeouts.
- Hand-edited `db/schema.rb` must match what the migration produces (column order, index name), or CI's schema load and `maintain_test_schema!` diverge.
- Constraint-name detection must not treat a label-index violation as a collision. The design in step 5 reads the constraint name; the label-constraint `unique_violation` trigger example proves it (one draw, propagation, unchanged counts). The non-uniqueness trigger example covers only non-`RecordNotUnique` failures.

## Checks

Configured checks only: `rubocop` (new Ruby files), `erb_lint`, `lint_solutions`, `index_solutions`, `suite` (`bin/terminal-suite`, which prepares the test database and runs `spec/models/journey_profile_spec.rb`, `spec/derived_from_ac/ema_10_acceptance_spec.rb` and, as regression, `spec/requests/journey_publication_spec.rb`, `spec/services/journeys/privacy_spec.rb`, `spec/system/journey_reader_spec.rb`). Remote: `scan_ruby`, `scan_js`, `lint`, `test`. No one-off command, network or operator input is needed.

## Sources consulted

- Supplied index `docs/learnings/INDEX.md`: holds no entries, so no learning applies. `docs/solutions/` has only `INDEX.md`/`README.md`.
- Read in full: `app/models/journey_profile.rb`, `app/models/journey_report.rb`, `db/migrate/20261212160000_create_journey_publication.rb`, `db/schema.rb` (journey tables, version line 13), `spec/rails_helper.rb`, `bin/terminal-suite`, `.cb/config.yml`, `docs/email-insights/publication.md`, `docs/plans.md`.
- `docs/conventions/testing/rspec/isolation.md`: no `allow_any_instance_of`, at most 1–2 partial-double methods → failure injection by database trigger, `draw_address` as the only stub.
- `docs/conventions/testing/rspec/data_format_migrations.md` (pattern 6) and receipt `initial-repository` (`.agents/skills/agent-rspec/SKILL.md`: fixtures only, no `destroy_all`/`delete_all`, no exact record counts) → relative counts, record-by-record cleanup, migration exercised in the spec.
- `docs/workflow/schema_change_checklist.md` and `docs/conventions/data_layer/schema_conventions.md` say migrations are always reversible. EMA-10 "Decisions settled" makes an explicit exception (`down` raises); the plan follows the issue. The two-step NOT NULL rule does not apply (new table).

## Review notes

- EMA-10-plan-criterion-classification (plan review, round 1): all five acceptance criteria are runner-verifiable through the configured suite — separate-connection collision recovery; reservation lifetime; isolated-schema migration/backfill and irreversible rollback; invalid-input atomicity; exhaustion/non-collision failure atomicity. Execution evidence belongs to later verification stages.
