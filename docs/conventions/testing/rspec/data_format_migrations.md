---
title: Data Format Migration Tests
description: Six test patterns for safely evolving JSONB/column data formats
category: convention
applies_to: [rspec, testing, migrations, jsonb, data-format]
last_updated: 2026-04-01
---

# Data Format Migration Tests

When you change how data is stored -- splitting a JSONB column into separate columns, renaming keys, restructuring nested data -- these six test patterns catch breakage before it reaches production.

## Pattern 1: Accessor contract tests

Test that model accessors return correct types and values using fixture data. Fixtures are real-world-shaped data, so if an accessor breaks against a fixture, it will break in production.

```ruby
# spec/models/event_spec.rb

describe Event do
  describe "accessor contracts (must work with fixtures)" do
    context "with conference_event fixture" do
      let(:event) { events(:conference_event) }

      it "reads title from the title column" do
        expect(event.title).to eq("Annual Developer Conference")
      end

      it "returns metadata as hash" do
        expect(event.metadata).to be_a(Hash)
        expect(event.metadata["organizer"]).to be_present
      end

      it "returns schedule_data as hash" do
        expect(event.schedule_data).to be_a(Hash)
        expect(event.schedule_data["sessions"]).to be_an(Array)
      end
    end

    # Test ALL fixtures, not just one -- catches inconsistent formats
    Event.all.each do |event|
      context "#{event.title}" do
        it "provides valid metadata" do
          expect(event.metadata).to be_a(Hash)
        end

        it "provides valid schedule data" do
          expect(event.schedule_data).to be_a(Hash)
        end
      end
    end
  end
end
```

**Why it works:** Uses actual fixtures, so format mismatches fail immediately. Testing all fixtures catches the common problem where one fixture was updated to the new format but others were not.

## Pattern 2: Null safety tests

Verify that nil or empty JSONB columns do not crash accessors. Views iterate over arrays, dig into hashes, and call methods on return values -- any of these explode on `nil`.

```ruby
# spec/models/event_spec.rb

describe Event do
  describe "null safety of accessors" do
    context "when columns are nil" do
      let(:event) { Event.new(metadata: nil, schedule: nil, location: nil) }

      it "metadata returns empty hash" do
        expect(event.metadata).to eq({})
      end

      it "tags returns empty array" do
        expect(event.tags).to eq([])
      end

      it "schedule_data returns empty hash" do
        expect(event.schedule_data).to eq({})
      end

      it "location_name returns nil safely" do
        expect(event.location_name).to be_nil
      end
    end

    context "when columns are partially filled" do
      let(:event) do
        Event.new(
          metadata: { "organizer" => "Acme", "capacity" => nil },
          schedule: nil,
          location: { "city" => "New York" }
        )
      end

      it "returns actual values where present" do
        expect(event.metadata["organizer"]).to eq("Acme")
        expect(event.location_name).to eq("New York")
      end

      it "returns empty array for missing arrays" do
        expect(event.tags).to eq([])
      end
    end
  end
end
```

**Why it works:** Catches `NoMethodError` on nil before views ever see it. Documents the expected null behavior so future developers know what accessors guarantee.

## Pattern 3: Fixture validation tests

A meta-test that validates fixture files themselves conform to the expected structure. Fixtures drift over time -- one developer adds a fixture in the old format, another updates a column name. This catches it.

```ruby
# spec/fixtures/events_spec.rb

describe "events fixtures" do
  fixture_files = Rails.root.glob("spec/fixtures/events*.yml")

  fixture_files.each do |fixture_file|
    context "#{fixture_file.basename}" do
      let(:fixtures) { YAML.safe_load_file(fixture_file).values }

      it "all fixtures have required columns" do
        fixtures.each do |fixture|
          expect(fixture).to have_key("title"),
            "Missing 'title' in #{fixture.inspect}"
          expect(fixture).to have_key("metadata"),
            "Missing 'metadata' column in #{fixture.inspect}"
        end
      end

      it "all fixtures have valid metadata structure" do
        fixtures.each do |fixture|
          metadata = fixture["metadata"]
          next unless metadata.present?

          expect(metadata).to have_key("version"),
            "Missing version in metadata for #{fixture.inspect}"
        end
      end

      it "no fixtures use old format keys" do
        fixtures.each do |fixture|
          metadata = fixture["metadata"] || {}

          expect(metadata).not_to have_key("event_schedule"),
            "Found old key 'event_schedule' in metadata (use 'schedule' column instead)"
          expect(metadata).not_to have_key("event_location"),
            "Found old key 'event_location' in metadata (use 'location' column instead)"
        end
      end
    end
  end
end
```

**Why it works:** Validates structure independently of model code. Catches mixed old/new formats across fixture files. Self-documenting -- the test shows what the correct fixture structure is.

## Pattern 4: View rendering tests

System tests that verify views render without errors after a format change. Accessor unit tests prove the model returns the right data; view tests prove the templates consume it correctly.

```ruby
# spec/system/admin/events_display_spec.rb

describe "Admin Event Display", type: :system do
  context "with fully populated event" do
    let(:event) { events(:conference_event) }

    before { visit admin_event_path(event) }

    it "displays the title" do
      expect(page).to have_content("Annual Developer Conference")
    end

    it "displays tags" do
      expect(page).to have_content("technology")
    end

    it "displays schedule info" do
      expect(page).to have_content("Opening Keynote")
    end

    it "does not error on the page" do
      expect(page.status_code).to eq(200)
      expect(page).to have_no_text("undefined method")
      expect(page).to have_no_text("NoMethodError")
    end
  end

  context "with event having nil columns" do
    let(:event) { Event.create!(title: "Minimal Event", metadata: nil, schedule: nil) }

    before { visit admin_event_path(event) }

    it "renders without errors" do
      expect(page.status_code).to eq(200)
      expect(page).to have_no_text("undefined method")
    end

    it "shows empty state gracefully" do
      expect(page).to have_content("Not available")
        .or have_content("No data")
        .or have_content("-")
    end
  end
end
```

**Why it works:** Catches template errors like calling `.each` on nil, accessing missing hash keys in ERB, or conditional logic that does not handle the new format.

## Pattern 5: Backwards compatibility tests

Only needed when you support both old and new formats simultaneously during a migration window. Test that old-format data still works with new code.

```ruby
# spec/models/event_spec.rb

describe Event do
  describe "backwards compatibility" do
    context "with v1 format data (everything in metadata)" do
      let(:event) do
        Event.create!(
          title: "Legacy Event",
          metadata: {
            "event_schedule" => [{ "time" => "9am", "session" => "Keynote" }],
            "event_location" => { "city" => "Boston" }
          },
          schedule: nil,
          location: nil
        )
      end

      it "reads schedule from old format if new columns are nil" do
        expect(event.schedule_data).to be_an(Array)
        expect(event.schedule_data.first["session"]).to eq("Keynote")
      end

      it "reads location from old format" do
        expect(event.location_name).to eq("Boston")
      end
    end

    context "with v2 format data (separate columns)" do
      let(:event) do
        Event.create!(
          title: "Modern Event",
          metadata: { "version" => "v2" },
          schedule: [{ "time" => "9am", "session" => "Keynote" }],
          location: { "city" => "Chicago" }
        )
      end

      it "prefers v2 columns over v1 metadata" do
        expect(event.location_name).to eq("Chicago")
      end
    end
  end
end
```

**Why it works:** Documents the migration window explicitly. Tests version detection logic. Remove these tests once the old format is fully migrated and the fallback code is deleted.

## Pattern 6: Migration integrity tests

Test that the migration itself transforms data correctly and can be reversed.

```ruby
# spec/migrations/split_event_metadata_spec.rb

describe "SplitEventMetadata migration" do
  it "creates new columns" do
    expect(Event.column_names).to include("schedule")
    expect(Event.column_names).to include("location")
  end

  it "preserves existing data after backfill" do
    # If the migration backfills data from the old column:
    expect(Event.where("schedule IS NOT NULL").count).to be > 0
  end

  it "can be rolled back" do
    migration = SplitEventMetadata.new
    expect { migration.down }.not_to raise_error
    expect(Event.column_names).not_to include("schedule")
  end
end
```

**Why it works:** Verifies the migration runs without data loss. Testing reversibility prevents panic when a deploy goes wrong and you need to roll back.

## When to apply these patterns

Apply all six patterns whenever you:

- Split a JSONB column into separate columns
- Rename keys inside a JSONB column
- Change the structure of nested data (array of strings to array of hashes, etc.)
- Add a new column that replaces data previously stored elsewhere

The goal is to make it impossible to merge a data format change that breaks views or tests. Fixtures validate their own structure, accessors have comprehensive tests, null safety is explicit, and views are tested with real data.
