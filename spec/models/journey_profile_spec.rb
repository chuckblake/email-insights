# frozen_string_literal: true

require "rails_helper"

# Allocation stubs only the public candidate seam, JourneyProfile.draw_address.
# Failures are injected with PostgreSQL triggers created inside the example's
# transaction, so the rollback removes them.
RSpec.describe JourneyProfile, type: :model do
  fixtures :accounts, :users

  around do |example|
    old = ENV["JOURNEY_INBOUND_DOMAIN"]
    ENV["JOURNEY_INBOUND_DOMAIN"] = "  INBOX.EXAMPLE.TEST  "
    example.run
  ensure
    ENV["JOURNEY_INBOUND_DOMAIN"] = old
  end

  def sha(address)
    Digest::SHA256.hexdigest(address.strip.downcase)
  end

  def candidate(name)
    "#{name}@inbox.example.test"
  end

  def collecting_report(offset = 0, account: accounts(:default_account))
    JourneyReport.create!(
      account: account, brand: "Synthetic Outdoors", slug: "profile-spec-#{SecureRandom.hex(8)}",
      week_of: Date.current.beginning_of_week + (100 + offset).weeks, status: "collecting"
    )
  end

  # A manually assigned or pre-migration profile: digest only, no reservation.
  def legacy_profile(report, address, label: "Legacy subscriber")
    report.profiles.create!(label: label, address_digest: sha(address))
  end

  def migration
    require Rails.root.join("db/migrate/20261212220000_create_journey_address_reservations.rb").to_s
    CreateJourneyAddressReservations.new
  end

  def quietly(&)
    ActiveRecord::Migration.suppress_messages(&)
  end

  def counts
    [ JourneyProfile.count, JourneyAddressReservation.count ]
  end

  def expect_no_writes(error_class, message: nil, &)
    before = counts
    expect(&).to raise_error(error_class) do |error|
      expect(error.message).to eq(message) if message
      expect(error.record.errors[:label]).not_to be_empty if error.is_a?(ActiveRecord::RecordInvalid)
    end
    expect(counts).to eq(before)
  end

  def provision_one(report, label)
    before = counts
    profile, address = JourneyProfile.provision!(report, label)
    expect(counts).to eq(before.map { |count| count + 1 })
    expect(profile).to be_persisted
    expect(profile.reload.journey_report_id).to eq(report.id)
    expect(profile.label).to eq(label)
    expect(profile.address_digest).to eq(sha(address))
    expect(JourneyAddressReservation.where(address_digest: sha(address)).count).to eq(1)
    [ profile, address ]
  end

  # Raises for one label after checking the reservation row is already written.
  def fail_profile_insert(label, uniqueness:)
    connection = ActiveRecord::Base.lease_connection
    name = connection.quote_table_name("profile_spec_failure_#{SecureRandom.hex(8)}")
    using = if uniqueness
      "USING ERRCODE = 'unique_violation', CONSTRAINT = 'index_journey_profiles_on_journey_report_id_and_label'"
    else
      "USING ERRCODE = 'raise_exception'"
    end
    connection.execute(<<~SQL)
      CREATE FUNCTION #{name}() RETURNS trigger LANGUAGE plpgsql AS $spec$
      BEGIN
        IF NEW.label = #{connection.quote(label)} THEN
          IF NOT EXISTS (SELECT 1 FROM journey_address_reservations WHERE address_digest = NEW.address_digest) THEN
            RAISE EXCEPTION 'spec: reservation was absent before profile write';
          END IF;
          RAISE EXCEPTION 'spec: injected profile failure' #{using};
        END IF;
        RETURN NEW;
      END;
      $spec$
    SQL
    connection.execute("CREATE TRIGGER #{name} BEFORE INSERT ON journey_profiles FOR EACH ROW EXECUTE FUNCTION #{name}()")
  end

  # A sequence survives the savepoint rollback, so only the first matching
  # INSERT raises a genuine PostgreSQL address uniqueness violation.
  def collide_once(table, address, index_name)
    connection = ActiveRecord::Base.lease_connection
    token = "profile_spec_collision_#{SecureRandom.hex(8)}"
    name = connection.quote_table_name(token)
    connection.execute("CREATE SEQUENCE #{connection.quote_table_name("#{token}_sequence")}")
    connection.execute(<<~SQL)
      CREATE FUNCTION #{name}() RETURNS trigger LANGUAGE plpgsql AS $spec$
      BEGIN
        IF NEW.address_digest = #{connection.quote(sha(address))} AND nextval(#{connection.quote("#{token}_sequence")}) = 1 THEN
          RAISE EXCEPTION 'spec: injected address collision'
            USING ERRCODE = 'unique_violation', CONSTRAINT = #{connection.quote(index_name)};
        END IF;
        RETURN NEW;
      END;
      $spec$
    SQL
    connection.execute("CREATE TRIGGER #{name} BEFORE INSERT ON #{table} FOR EACH ROW EXECUTE FUNCTION #{name}()")
  end

  describe ".digest" do
    it "hashes the stripped, lowercased full address" do
      address = "  Manually-Assigned@INBOX.EXAMPLE.TEST\n"

      expect(described_class.digest(address)).to eq(sha(address))
    end
  end

  describe ".provision!" do
    it "returns a persisted profile and its address, with one matching reservation" do
      address = candidate("first-allocation")
      allow(described_class).to receive(:draw_address).and_return(address)

      _profile, returned = provision_one(collecting_report, "First subscriber")

      expect(returned).to eq(address)
      expect(described_class).to have_received(:draw_address).with("inbox.example.test").once
    end

    it "skips a reserved candidate without changing its reservation" do
      taken = candidate("already-reserved")
      fresh = candidate("available")
      reservation = JourneyAddressReservation.create!(address_digest: sha(taken))
      attributes = reservation.attributes
      allow(described_class).to receive(:draw_address).and_return(taken, fresh)

      _profile, address = provision_one(collecting_report, "New subscriber")

      expect(address).to eq(fresh)
      expect(reservation.reload.attributes).to eq(attributes)
      expect(described_class).to have_received(:draw_address).twice
    end

    it "skips a live profile digest that has no reservation" do
      taken = candidate("unbackfilled-manual")
      fresh = candidate("after-live-collision")
      original = legacy_profile(collecting_report, taken)
      allow(described_class).to receive(:draw_address).and_return(taken, fresh)

      _profile, address = provision_one(collecting_report(1, account: accounts(:other_account)), "Other account")

      expect(address).to eq(fresh)
      expect(original.reload.address_digest).to eq(sha(taken))
      expect(JourneyAddressReservation.exists?(address_digest: sha(taken))).to be(false)
      expect(described_class).to have_received(:draw_address).twice
    end

    {
      "journey_address_reservations" => "index_journey_address_reservations_on_address_digest",
      "journey_profiles" => "index_journey_profiles_on_address_digest"
    }.each do |table, index_name|
      it "redraws after a database address uniqueness violation on #{table}" do
        taken = candidate("database-collision")
        fresh = candidate("database-recovery")
        collide_once(table, taken, index_name)
        allow(described_class).to receive(:draw_address).and_return(taken, fresh)

        _profile, address = provision_one(collecting_report, "Database recovery")

        expect(address).to eq(fresh)
        expect(JourneyAddressReservation.exists?(address_digest: sha(taken))).to be(false)
        expect(described_class).to have_received(:draw_address).twice
      end
    end

    { "blank" => "   ", "over 40 characters" => "L" * 41, "email-bearing" => "reader@example.test" }.each do |description, label|
      it "rejects a #{description} label without writing" do
        report = collecting_report
        allow(described_class).to receive(:draw_address).and_return(candidate("valid-candidate"))

        expect_no_writes(ActiveRecord::RecordInvalid) { described_class.provision!(report, label) }
      end
    end

    it "rejects a label already used in the report without writing" do
      report = collecting_report
      legacy_profile(report, candidate("existing-label"), label: "Duplicate subscriber")
      allow(described_class).to receive(:draw_address).and_return(candidate("unused-candidate"))

      expect_no_writes(ActiveRecord::RecordInvalid) { described_class.provision!(report, "Duplicate subscriber") }
    end

    %w[draft failed approved published withdrawn].each do |status|
      it "rejects a #{status} report without writing" do
        report = collecting_report
        report.update_columns(status: status)
        allow(described_class).to receive(:draw_address).and_return(candidate("unused-candidate"))

        expect_no_writes(JourneyReport::Conflict, message: "Reopen the issue first") do
          described_class.provision!(report, "Valid subscriber")
        end
      end
    end

    it "keeps the inbound-domain configuration error" do
      report = collecting_report
      ENV["JOURNEY_INBOUND_DOMAIN"] = "   "

      expect_no_writes(JourneyReport::Conflict, message: "Set JOURNEY_INBOUND_DOMAIN") do
        described_class.provision!(report, "Valid subscriber")
      end
    end

    it "stops after 100 colliding draws without writing" do
      taken = candidate("exhausted")
      JourneyAddressReservation.create!(address_digest: sha(taken))
      report = collecting_report
      allow(described_class).to receive(:draw_address).and_return(taken)

      expect_no_writes(JourneyReport::Conflict, message: "Could not allocate a tracking address. Try again.") do
        described_class.provision!(report, "Valid subscriber")
      end
      expect(described_class).to have_received(:draw_address).exactly(100).times
    end

    [
      [ "a non-collision profile-write failure", false, ActiveRecord::StatementInvalid ],
      [ "a label uniqueness violation", true, ActiveRecord::RecordNotUnique ]
    ].each do |description, uniqueness, error_class|
      it "propagates #{description} without a redraw and frees the candidate" do
        report = collecting_report
        address = candidate("rolled-back-candidate")
        fail_profile_insert("Injected failure", uniqueness: uniqueness)
        allow(described_class).to receive(:draw_address).and_return(address)
        before = counts

        expect { described_class.provision!(report, "Injected failure") }.to raise_error(error_class) do |error|
          expect(error.message).to include("spec: injected profile failure")
          expect(error).not_to be_a(ActiveRecord::RecordNotUnique) unless uniqueness
        end
        expect(counts).to eq(before)
        expect(JourneyAddressReservation.exists?(address_digest: sha(address))).to be(false)
        expect(described_class).to have_received(:draw_address).once

        _profile, recovered = provision_one(report, "Recovered subscriber")
        expect(recovered).to eq(address)
      end
    end
  end

  describe "reservation lifetime" do
    %w[issued backfilled].each do |origin|
      %w[profile_destruction report_destruction report_withdrawal].each do |operation|
        it "keeps a #{origin} reservation after #{operation} and skips its candidate" do
          report = collecting_report
          taken = candidate("manual-historical-name")
          fresh = candidate("after-retirement")
          allow(described_class).to receive(:draw_address).and_return(taken)
          profile = if origin == "issued"
            described_class.provision!(report, "Original subscriber").first
          else
            legacy = legacy_profile(report, taken)
            expect(JourneyAddressReservation.exists?(address_digest: sha(taken))).to be(false)
            quietly { migration.backfill }
            legacy
          end
          reservation = JourneyAddressReservation.find_by!(address_digest: sha(taken))
          attributes = reservation.attributes

          case operation
          when "profile_destruction" then profile.destroy!
          when "report_destruction" then report.destroy!
          when "report_withdrawal" then report.withdraw!
          end

          expect(reservation.reload.attributes).to eq(attributes)
          allow(described_class).to receive(:draw_address).and_return(taken, fresh)
          _profile, address = provision_one(collecting_report(1, account: accounts(:other_account)), "Replacement subscriber")
          expect(address).to eq(fresh)
          expect(reservation.reload.attributes).to eq(attributes)
        end
      end
    end
  end

  context "with committed reports and separate database connections" do
    self.use_transactional_tests = false

    it "gives distinct addresses when both reports first draw the same candidate" do
      reports = []
      threads = []
      barrier = Concurrent::CyclicBarrier.new(2)
      attempts = Concurrent::Map.new
      shared = candidate("concurrent-shared-#{SecureRandom.hex(6)}")
      alternatives = Array.new(2) { |index| candidate("concurrent-#{index}-#{SecureRandom.hex(6)}") }
      begin
        reports << collecting_report(10)
        reports << collecting_report(11, account: accounts(:other_account))
        before = counts
        allow(described_class).to receive(:draw_address) do |domain|
          raise "Unexpected inbound domain: #{domain}" unless domain == "inbox.example.test"

          index = Thread.current[:profile_spec_worker]
          attempt = attempts.compute(index) { |count| count.to_i + 1 }
          next alternatives.fetch(index) if attempt > 1
          raise "Workers did not both draw the shared candidate" unless barrier.wait(10)

          shared
        end

        reports.each_with_index do |report, index|
          threads << Thread.new do
            Thread.current.report_on_exception = false
            Thread.current[:profile_spec_worker] = index
            ActiveRecord::Base.connection_pool.with_connection do |connection|
              connection.execute("SET statement_timeout = '10s'")
              begin
                profile, address = described_class.provision!(JourneyReport.find(report.id), "Concurrent subscriber")
                [ profile.id, address, connection.select_value("SELECT pg_backend_pid()") ]
              ensure
                connection.execute("RESET statement_timeout")
              end
            end
          end
        end
        threads.each { |thread| raise "Concurrent provisioning timed out" unless thread.join(15) }
        results = threads.map(&:value)

        expect(results.map(&:last).uniq.length).to eq(2)
        expect(results.map(&:second).uniq.length).to eq(2)
        expect(counts).to eq(before.map { |count| count + 2 })
        expect([ attempts[0], attempts[1] ].sort).to eq([ 1, 2 ])
        results.each do |profile_id, address, _backend|
          expect(described_class.find(profile_id).address_digest).to eq(sha(address))
          expect(JourneyAddressReservation.where(address_digest: sha(address)).count).to eq(1)
        end
      ensure
        threads.each do |thread|
          thread.kill if thread.alive?
          begin
            thread.join(5)
          rescue StandardError
            nil # The main join above already reported a worker failure.
          end
        end
        begin
          reports.reverse_each { |report| report.destroy! if report.persisted? }
        ensure
          digests = [ shared, *alternatives ].map { |address| sha(address) }
          JourneyAddressReservation.where(address_digest: digests).find_each(&:destroy!)
        end
      end
    end
  end

  describe "CreateJourneyAddressReservations" do
    # Runs the real migration against copies of the journey tables in a
    # throwaway schema. Only raw SQL runs while the search path points there;
    # the example's transaction removes the schema.
    def with_legacy_schema
      collecting = collecting_report(20)
      withdrawn = collecting_report(21)
      profiles = [
        legacy_profile(collecting, candidate("manual-old-first"), label: "Collecting legacy"),
        legacy_profile(withdrawn, candidate("manual-old-second"), label: "Withdrawn legacy"),
        legacy_profile(collecting, candidate("manual-old-third"), label: "Repeated digest")
      ]
      withdrawn.withdraw!
      connection = ActiveRecord::Base.lease_connection
      schema = "profile_spec_legacy_#{SecureRandom.hex(8)}"
      original_path = connection.select_value("SHOW search_path")
      connection.execute("CREATE SCHEMA #{schema}")
      %w[journey_reports journey_profiles journey_events].each do |table|
        # INCLUDING IDENTITY: newer Rails makes "id" an identity column, which
        # INCLUDING DEFAULTS alone does not copy (it only copies a serial default).
        connection.execute("CREATE TABLE #{schema}.#{table} (LIKE public.#{table} INCLUDING DEFAULTS INCLUDING IDENTITY)")
      end
      connection.execute("INSERT INTO #{schema}.journey_reports SELECT * FROM public.journey_reports WHERE id IN (#{collecting.id}, #{withdrawn.id})")
      connection.execute("INSERT INTO #{schema}.journey_profiles SELECT * FROM public.journey_profiles WHERE id IN (#{profiles.map(&:id).join(', ')})")
      # Two profiles share one digest; the backfill reserves it once.
      connection.execute("UPDATE #{schema}.journey_profiles SET address_digest = #{connection.quote(profiles.first.address_digest)} WHERE id = #{profiles.last.id}")
      # LIKE INCLUDING DEFAULTS omits identity generation, so supply event IDs explicitly.
      profiles.first(2).each_with_index do |profile, index|
        connection.execute(<<~SQL)
          INSERT INTO #{schema}.journey_events (id, journey_profile_id, kind, subject, occurred_at, created_at, updated_at)
          VALUES (#{index + 1}, #{profile.id}, 'email', 'Synthetic evidence #{index}', now(), now(), now())
        SQL
      end
      begin
        connection.execute("SET LOCAL search_path TO #{schema}, public")
        yield connection, schema
      ensure
        connection.execute("SET LOCAL search_path TO #{original_path}")
      end
    end

    def snapshot(connection, table)
      connection.select_all("SELECT * FROM #{table} ORDER BY id").to_a
    end

    it "reserves every distinct stored digest, repeats safely and refuses rollback" do
      migrator = migration
      with_legacy_schema do |connection, schema|
        profiles = snapshot(connection, "#{schema}.journey_profiles")
        events = snapshot(connection, "#{schema}.journey_events")
        reports = snapshot(connection, "#{schema}.journey_reports")
        public_reservations = snapshot(connection, "public.journey_address_reservations")

        quietly { migrator.migrate(:up) }

        reserved = connection.select_values("SELECT address_digest FROM #{schema}.journey_address_reservations ORDER BY address_digest")
        expect(reserved).to eq(profiles.map { |row| row.fetch("address_digest") }.uniq.sort)
        expect(snapshot(connection, "#{schema}.journey_profiles")).to eq(profiles)
        expect(snapshot(connection, "#{schema}.journey_events")).to eq(events)
        expect(snapshot(connection, "#{schema}.journey_reports")).to eq(reports)

        # A reservation whose profile no longer exists is kept as it is.
        orphan = sha(candidate("previously-deleted-profile"))
        connection.execute("INSERT INTO #{schema}.journey_address_reservations (address_digest) VALUES (#{connection.quote(orphan)})")
        reservations = snapshot(connection, "#{schema}.journey_address_reservations")
        2.times { quietly { migrator.backfill } }
        expect(snapshot(connection, "#{schema}.journey_address_reservations")).to eq(reservations)

        expect { quietly { migrator.migrate(:down) } }.to raise_error(ActiveRecord::IrreversibleMigration)
        expect(snapshot(connection, "#{schema}.journey_address_reservations")).to eq(reservations)
        expect(snapshot(connection, "#{schema}.journey_profiles")).to eq(profiles)
        expect(snapshot(connection, "#{schema}.journey_events")).to eq(events)
        expect(snapshot(connection, "public.journey_address_reservations")).to eq(public_reservations)
      end
    end

    it "rolls the new table back when the backfill fails" do
      migrator = migration
      with_legacy_schema do |connection, schema|
        connection.execute("ALTER TABLE #{schema}.journey_profiles ALTER COLUMN address_digest DROP NOT NULL")
        connection.execute("UPDATE #{schema}.journey_profiles SET address_digest = NULL")
        profiles = snapshot(connection, "#{schema}.journey_profiles")
        events = snapshot(connection, "#{schema}.journey_events")

        expect do
          connection.transaction(requires_new: true) { quietly { migrator.migrate(:up) } }
        end.to raise_error(ActiveRecord::NotNullViolation)

        expect(connection.select_value("SELECT to_regclass('#{schema}.journey_address_reservations')")).to be_nil
        expect(snapshot(connection, "#{schema}.journey_profiles")).to eq(profiles)
        expect(snapshot(connection, "#{schema}.journey_events")).to eq(events)
      end
    end
  end
end
