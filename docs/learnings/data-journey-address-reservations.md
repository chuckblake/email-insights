---
title: Permanent journey address reservations
domain: data
status: active
last_updated: 2026-12-12
sources:
  - app/models/journey_profile.rb
  - app/models/journey_address_reservation.rb
  - db/migrate/20261212220000_create_journey_address_reservations.rb
  - docs/email-insights/publication.md
source_hash: 589377ec31216a43
---

# Permanent journey address reservations

## What it is

Every journey tracking address that the app issues leaves a permanent, digest-only reservation row. The row has no profile, report or account link, so deleting a profile, deleting a report or withdrawing a report never frees the address. `JourneyProfile.provision!` creates the reservation and the profile together in one report-locked transaction.

## Why it exists

Profile digests were unique only among surviving profiles. After a profile or report was deleted, a later draw could issue the same address to a new signup, which would mix mail from two signups. A separate table that nothing cascades into keeps the history after the profile is gone.

## Where it lives

- `app/models/journey_profile.rb` — `provision!` locks the report, prevalidates the label, then retries up to `MAX_ADDRESS_DRAWS` (100) candidates from `draw_address(domain)`. Each attempt runs in a savepoint (`reserve`).
- `app/models/journey_address_reservation.rb` — the minimal model. Only `address_digest`, NOT NULL, with a database unique index.
- `db/migrate/20261212220000_create_journey_address_reservations.rb` — creates the table and backfills every stored profile digest with `ON CONFLICT DO NOTHING`. `down` raises `ActiveRecord::IrreversibleMigration`.
- `docs/email-insights/publication.md` — operator-facing description of reservation lifetime and the 409 `Could not allocate a tracking address. Try again.`

## How to extend it

1. Issue a tracking address only through `JourneyProfile.provision!`. Do not create profiles or reservations by hand outside tests.
2. Change address generation only in `JourneyProfile.draw_address(domain)`. It returns a full candidate address. Model tests stub it and must not pin its default format.
3. Retry only when PostgreSQL reports a unique violation on one of the two `ADDRESS_INDEXES`. Read the constraint name from `error.cause.result`. Any other error, including a unique violation on the label index, must propagate and roll the attempt back.
4. Never add a delete path or an `ON DELETE` cascade to reservations. Backfill only with conflict-safe SQL.

## Common pitfalls

- Name helpers so they do not shadow `Class` or Active Record core methods. The provisioning helper is `allocate_address`, not `allocate`. See the rule in `docs/pitfalls/data-pitfalls.md`.
- A blanket `rescue ActiveRecord::RecordNotUnique` would also retry label violations. Check the constraint name.
- The migration cannot reserve addresses whose profiles were deleted before it ran, because only digests of surviving profiles exist.
- This differs from `docs/conventions/data_layer/schema_conventions.md`, which asks for reversible migrations. EMA-10 made an explicit exception: dropping the table would forget issued addresses.

## See also

- `docs/email-insights/publication.md` — the publication workflow and evidence handling.
- `docs/conventions/data_layer/schema_conventions.md` — migration conventions this change deliberately departs from.
