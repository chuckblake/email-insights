---
title: "CSV Import & Export"
description: "Background CSV import with per-row downloadable error report, template download, and streamed or background-emailed export"
category: pattern
status: PATTERN
applies_to: [csv, import, export, bulk, activerecord-import, upload]
last_updated: 2026-07-19
---

# CSV Import & Export

Users upload a CSV of records; a background job validates and bulk-inserts rows, producing a downloadable per-row error report. Users download a template file to fill in, and export records as CSV — streamed inline for small sets, background + email link beyond a threshold.

## When to use / when not to

- **Use when:** users need to move >~20 records in or out (migrations from other tools, bulk onboarding, reporting).
- **Don't use when:** a handful of records — a plain `_form` is less machinery. For admin-only one-offs, a console script beats building UI.
- **Related decision:** none open; jobs follow ADR 0006 (SolidQueue).

## Data model

One `imports` table tracks each upload through its lifecycle. The uploaded file and generated error report are Active Storage attachments (kernel already ships R2/S3 storage).

```ruby
create_table :imports do |t|
  t.references :account, null: false, foreign_key: true
  t.references :created_by_user, null: false, foreign_key: { to_table: :users }
  t.string  :importable_type, null: false     # e.g. "Contact" — one table serves all import kinds
  t.integer :status, null: false, default: 0
  t.integer :row_count, null: false, default: 0
  t.integer :processed_count, null: false, default: 0
  t.integer :error_count, null: false, default: 0
  t.boolean :dry_run, null: false, default: false
  t.timestamps
end
add_index :imports, [:account_id, :status]
```

```ruby
class Import < ApplicationRecord
  belongs_to :account
  belongs_to :created_by_user, class_name: "User"
  has_one_attached :file           # the uploaded CSV
  has_one_attached :error_report   # generated per-row error CSV

  enum :status, { pending: 0, processing: 1, completed: 2, completed_with_errors: 3, failed: 4 }
  # Badge mapping: pending → gray, processing → blue, completed → green,
  # completed_with_errors → yellow, failed → red (admin_badge variants)

  validates :importable_type, presence: true
end
```

## Dependencies

- **Gems (new):** `activerecord-import` (bulk insert), `csv` (bundled gem since Ruby 3.4 — must be in the Gemfile explicitly).
- **Kernel features assumed:** Active Storage (R2/S3), SolidQueue, Account tenancy, admin `_resource_index` scaffolding, mailer stack (for export links).

## Bonding

- **Tenancy:** `imports.account_id`; imported rows are created inside the import's account scope. All lookups via `current_user.account.imports`.
- **Authorization:** request specs prove another account's user gets 404 on show/error-report/download.
- **Audit events (pending):** will emit `import.completed`, `export.generated` once the audit-log pattern lands.
- **Jobs:** `CsvImportJob`, `CsvExportJob` — ids not objects, re-found via account scope, idempotent (see Steps), logs tagged `[CsvImportJob]`.
- **UI slots:** imports index (status badges, Filterable on status), show (progress + error report download), upload form, nav entry under the owning feature; export button on the target resource's index.

## Steps

1. **Migration + model** as above (`db/migrate/`, `app/models/import.rb`).
2. **Template download** — a controller action that renders the canonical header row + one example row with `send_data`, so users fill in a file that round-trips. Keep the header list as a constant on the row-builder service (single source of truth for parsing AND the template).
3. **Row mapper service** — `app/services/imports/row_mapper.rb`: turns one CSV row into attributes. Owns header aliasing (see Gotchas), normalization (strip, downcase emails), and per-row validation via `Model.new(attrs).validate` collecting `errors.full_messages`.
4. **`CsvImportJob`** — `app/jobs/csv_import_job.rb`:
   ```ruby
   class CsvImportJob < ApplicationJob
     limits_concurrency to: 1, key: ->(import_id) { "import_#{import_id}" }

     def perform(import_id)
       import = Import.find(import_id)            # id, not object
       return if import.completed?                # idempotency guard
       import.processing!
       # 1. Dry-run pass: stream rows, validate all, collect [row_number, errors]
       # 2. If dry_run? → write error report, finish without inserting
       # 3. Insert pass: valid rows in batches via Model.import(batch, validate: false)
       #    (already validated in pass 1), inside account scope, upserting on the
       #    natural key: on_duplicate_key_update keyed on a unique index
       # 4. Attach error report CSV (row_number, field, message + original row values)
       # 5. Update counts; status = errors.any? ? :completed_with_errors : :completed
     end
   end
   ```
   Stream with `CSV.foreach` / `import.file.open` — never `CSV.read` the whole file into memory.
5. **Idempotent re-import:** define the natural key per importable (e.g. email for contacts), back it with a unique index, and use `Model.import(rows, on_duplicate_key_update: {...})`. Re-uploading the same file must update, not duplicate.
6. **Controller + routes** — `imports#new/create/show`, member route for `error_report` download, collection route for `template`. `create` attaches the file, creates the record `pending`, enqueues `CsvImportJob.perform_later(import.id)`, redirects to show.
7. **Show view** — status badge, `processed_count`/`row_count`, error report download link when present. Poll via Turbo Frame refresh or broadcast via `BackgroundBroadcastable` if live progress is wanted.
8. **Export** — on the target resource's controller:
   - Under threshold (e.g. 5,000 rows): stream inline — `send_data` with an Enumerator writing CSV rows from `find_each`.
   - Over threshold: enqueue `CsvExportJob.perform_later(account.id, user.id, filter_params)` → job builds the CSV inside account scope, attaches it to an `Export` record (or reuse `Import`'s table shape), emails a signed download link via the mailer stack.
9. **Tests** (below), then update this doc with anything the build taught you (same PR).

## Tests

- Model spec: status transitions, validations.
- Job spec: happy path (all rows inserted, status `completed`); mixed file (bad rows land in error report with row numbers, good rows inserted, status `completed_with_errors`); re-running the job on a completed import is a no-op; re-importing the same file doesn't duplicate.
- Request spec: create enqueues job; template download has the canonical headers; cross-account access is 404.
- System spec: upload a small fixture CSV → see completed status and counts.

## Gotchas

The edge-case checklist — every one of these has burned a real import feature:

1. **Encoding:** open with `encoding: "bom|utf-8"`; Excel exports are often Windows-1252 — rescue `CSV::MalformedCSVError` / `Encoding::InvalidByteSequenceError` into a friendly "re-save as UTF-8 CSV" error, don't 500.
2. **BOM:** the `bom|utf-8` mode strips it; without this the first header becomes `"\xEF\xBB\xBFemail"` and header matching silently fails.
3. **Header aliasing:** accept human variants (`"Email"`, `"E-mail"`, `"email_address"` → `:email_address`) via an alias map in the row mapper; error clearly on genuinely unknown/missing headers, listing what was expected.
4. **Dry-run validation pass:** always validate the whole file before inserting anything — half-imported files are the worst outcome. Expose `dry_run: true` as a "Validate only" checkbox for free.
5. **Idempotent re-import:** natural key + unique index + upsert (step 5). Users *will* fix errors and re-upload the same file.
6. **`activerecord-import` skips validations and callbacks by default** — validate in the dry-run pass, and remember counter caches and `after_create` side effects don't fire; recompute counters (`Model.reset_counters`) or trigger side effects explicitly after the batch.
7. Skip fully-blank rows; strip whitespace on every cell before validation.
8. Cap accepted file size (reject > ~10 MB at the controller) and always report row numbers as they appear in the user's file (header = row 1).

## Related patterns

- [background-jobs.md](background-jobs.md) — the job idiom this pattern's jobs follow
- [filtering-and-sorting.md](filtering-and-sorting.md) — exports should honor the current index filters
- `docs/conventions/integrations/solid_queue_patterns.md`, `docs/email.md`
