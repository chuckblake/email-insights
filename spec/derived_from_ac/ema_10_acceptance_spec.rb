require "rails_helper"
require "digest"
require "timeout"

# Independent EMA-10 acceptance tests. No application source or implementer specs
# are read. Only the public candidate seam is stubbed; all writes use PostgreSQL.
# No supplied support harness covers journeys. Account/user fixtures and the Rails
# model-spec harness supply the common setup. Journey records are example-local.
# The manifest has no journey/event fixture: report setup uses normal public
# ActiveRecord attributes; migration events use the real table's column layout.
RSpec.describe "EMA-10 permanent journey address reservations", type: :model do
  fixtures :accounts, :users

  around do |example|
    original_domain = ENV["JOURNEY_INBOUND_DOMAIN"]
    ENV["JOURNEY_INBOUND_DOMAIN"] = "  ACCEPTANCE.EXAMPLE.TEST  "
    example.run
  ensure
    if original_domain.nil?
      ENV.delete("JOURNEY_INBOUND_DOMAIN")
    else
      ENV["JOURNEY_INBOUND_DOMAIN"] = original_domain
    end
  end

  def expected_digest(address)
    Digest::SHA256.hexdigest(address.strip.downcase)
  end

  def candidate(name)
    "#{name}@acceptance.example.test"
  end

  def collecting_report(offset = 0, account: accounts(:default_account))
    JourneyReport.create!(
      account: account,
      brand: "Synthetic Outdoors",
      slug: "ema-10-acceptance-#{SecureRandom.hex(10)}",
      week_of: Date.current.beginning_of_week + (100 + offset).weeks,
      status: "collecting"
    )
  end

  def legacy_profile(report, address, label: "Legacy subscriber")
    report.profiles.create!(label: label, address_digest: expected_digest(address))
  end

  def migration
    require Rails.root.join("db/migrate/20261212220000_create_journey_address_reservations.rb").to_s
    CreateJourneyAddressReservations.new
  end

  def quietly
    ActiveRecord::Migration.suppress_messages { yield }
  end

  def allocation_counts
    [ JourneyProfile.count, JourneyAddressReservation.count ]
  end

  def expect_atomic_failure(error_class, message: nil)
    before_counts = allocation_counts
    expect { yield }.to raise_error(error_class) do |error|
      expect(error.message).to eq(message) if message
      expect(error.record.errors[:label]).not_to be_empty if error.is_a?(ActiveRecord::RecordInvalid)
    end
    expect(allocation_counts).to eq(before_counts)
  end

  def allocate_one(report, label)
    before_counts = allocation_counts
    profile, address = JourneyProfile.provision!(report, label)
    expect(allocation_counts).to eq(before_counts.map { |count| count + 1 })
    expect(profile).to be_persisted
    expect(profile.reload.journey_report_id).to eq(report.id)
    expect(profile.label).to eq(label)
    expect(profile.address_digest).to eq(expected_digest(address))
    expect(JourneyAddressReservation.where(address_digest: expected_digest(address)).count).to eq(1)
    [ profile, address ]
  end

  # Database failures are injected at the declared INSERT boundary, after the
  # reservation is visible. The enclosing transactional example removes the DDL.
  def inject_profile_failure(label, uniqueness: false)
    ActiveRecord::Base.connection_pool.with_connection do |connection|
      name = connection.quote_table_name("ema10_failure_#{SecureRandom.hex(8)}")
      constraint = if uniqueness
        "USING ERRCODE = 'unique_violation', CONSTRAINT = 'index_journey_profiles_on_journey_report_id_and_label'"
      else
        "USING ERRCODE = 'raise_exception'"
      end
      connection.execute(<<~SQL)
        CREATE FUNCTION #{name}() RETURNS trigger LANGUAGE plpgsql AS $acceptance$
        BEGIN
          IF NEW.label = #{connection.quote(label)} THEN
            IF NOT EXISTS (
              SELECT 1 FROM journey_address_reservations
              WHERE address_digest = NEW.address_digest
            ) THEN
              RAISE EXCEPTION 'acceptance: reservation was absent before profile write';
            END IF;
            RAISE EXCEPTION 'acceptance: injected profile failure' #{constraint};
          END IF;
          RETURN NEW;
        END;
        $acceptance$
      SQL
      connection.execute(<<~SQL)
        CREATE TRIGGER #{name} BEFORE INSERT ON journey_profiles
        FOR EACH ROW EXECUTE FUNCTION #{name}()
      SQL
    end
  end

  # A sequence does not roll back with a savepoint, so precisely the first
  # matching INSERT raises a genuine PostgreSQL address uniqueness error.
  def inject_first_digest_collision(table, address, index_name)
    ActiveRecord::Base.connection_pool.with_connection do |connection|
      token = "ema10_collision_#{SecureRandom.hex(8)}"
      name = connection.quote_table_name(token)
      sequence = connection.quote_table_name("#{token}_sequence")
      connection.execute("CREATE SEQUENCE #{sequence}")
      connection.execute(<<~SQL)
        CREATE FUNCTION #{name}() RETURNS trigger LANGUAGE plpgsql AS $acceptance$
        BEGIN
          IF NEW.address_digest = #{connection.quote(expected_digest(address))} THEN
            IF nextval(#{connection.quote("#{token}_sequence")}) = 1 THEN
              RAISE EXCEPTION 'acceptance: injected address collision'
                USING ERRCODE = 'unique_violation', CONSTRAINT = #{connection.quote(index_name)};
            END IF;
          END IF;
          RETURN NEW;
        END;
        $acceptance$
      SQL
      connection.execute(<<~SQL)
        CREATE TRIGGER #{name} BEFORE INSERT ON #{connection.quote_table_name(table)}
        FOR EACH ROW EXECUTE FUNCTION #{name}()
      SQL
    end
  end

  describe ".digest" do
    it "normalizes the complete address before hashing", source_criterion: "EMA-10 settled digest contract" do
      address = "  Manually-Assigned@ACCEPTANCE.EXAMPLE.TEST\n"
      expect(JourneyProfile.digest(address)).to eq(expected_digest(address))
    end
  end

  describe ".provision!" do
    it "persists a profile and one matching reservation at the normalized domain", source_criterion: "EMA-10 AC1" do
      address = candidate("first-allocation")
      allow(JourneyProfile).to receive(:draw_address).and_return(address)

      _profile, returned_address = allocate_one(collecting_report, "First subscriber")

      expect(returned_address).to eq(address)
      expect(JourneyProfile).to have_received(:draw_address).with("acceptance.example.test").once
    end

    it "skips a reservation belonging to no surviving profile", source_criterion: "EMA-10 AC1" do
      occupied = candidate("already-reserved")
      fresh = candidate("available")
      reservation = JourneyAddressReservation.create!(address_digest: expected_digest(occupied))
      original_attributes = reservation.attributes
      allow(JourneyProfile).to receive(:draw_address).and_return(occupied, fresh)

      _profile, address = allocate_one(collecting_report, "New subscriber")

      expect(address).to eq(fresh)
      expect(reservation.reload.attributes).to eq(original_attributes)
      expect(JourneyProfile).to have_received(:draw_address).twice
    end

    it "skips a live digest that has no reservation", source_criterion: "EMA-10 AC1" do
      occupied = candidate("unbackfilled-manual")
      fresh = candidate("after-live-collision")
      original = legacy_profile(collecting_report, occupied)
      expect(JourneyAddressReservation.exists?(address_digest: expected_digest(occupied))).to be(false)
      allow(JourneyProfile).to receive(:draw_address).and_return(occupied, fresh)

      _profile, address = allocate_one(collecting_report(1, account: accounts(:other_account)), "Other account")

      expect(address).to eq(fresh)
      expect(original.reload.address_digest).to eq(expected_digest(occupied))
      expect(JourneyAddressReservation.exists?(address_digest: expected_digest(occupied))).to be(false)
      expect(JourneyProfile).to have_received(:draw_address).twice
    end

    {
      "journey_address_reservations" => "index_journey_address_reservations_on_address_digest",
      "journey_profiles" => "index_journey_profiles_on_address_digest"
    }.each do |table, index_name|
      it "recovers from a database address uniqueness error on #{table}", source_criterion: "EMA-10 AC1" do
        occupied = candidate("database-collision")
        fresh = candidate("database-recovery")
        inject_first_digest_collision(table, occupied, index_name)
        allow(JourneyProfile).to receive(:draw_address).and_return(occupied, fresh)

        _profile, address = allocate_one(collecting_report, "Database recovery")

        expect(address).to eq(fresh)
        expect(JourneyAddressReservation.exists?(address_digest: expected_digest(occupied))).to be(false)
        expect(JourneyProfile).to have_received(:draw_address).twice
      end
    end

    {
      "blank" => "   ",
      "over 40 characters" => "L" * 41,
      "email-bearing" => "reader@example.test"
    }.each do |description, label|
      it "rejects a #{description} label without either write", source_criterion: "EMA-10 AC4" do
        report = collecting_report
        allow(JourneyProfile).to receive(:draw_address).and_return(candidate("valid-candidate"))

        expect_atomic_failure(ActiveRecord::RecordInvalid) { JourneyProfile.provision!(report, label) }
      end
    end

    it "rejects a duplicate label in the same report without either write", source_criterion: "EMA-10 AC4" do
      report = collecting_report
      legacy_profile(report, candidate("existing-label"), label: "Duplicate subscriber")
      allow(JourneyProfile).to receive(:draw_address).and_return(candidate("unused-candidate"))

      expect_atomic_failure(ActiveRecord::RecordInvalid) do
        JourneyProfile.provision!(report, "Duplicate subscriber")
      end
    end

    %w[draft failed approved published withdrawn].each do |status|
      it "rejects a #{status} report without either write", source_criterion: "EMA-10 AC4" do
        report = collecting_report
        # Set only the fixture state; editorial transition prerequisites are
        # outside the provisioning contract being exercised here.
        report.update_columns(status: status)
        allow(JourneyProfile).to receive(:draw_address).and_return(candidate("unused-candidate"))

        expect_atomic_failure(JourneyReport::Conflict, message: "Reopen the issue first") do
          JourneyProfile.provision!(report, "Valid subscriber")
        end
      end
    end

    it "retains the inbound-domain configuration error", source_criterion: "EMA-10 settled domain contract" do
      report = collecting_report
      ENV["JOURNEY_INBOUND_DOMAIN"] = "   "

      expect_atomic_failure(JourneyReport::Conflict, message: "Set JOURNEY_INBOUND_DOMAIN") do
        JourneyProfile.provision!(report, "Valid subscriber")
      end
    end

    it "stops after exactly 100 colliding draws without either write", source_criterion: "EMA-10 AC5" do
      occupied = candidate("exhausted")
      JourneyAddressReservation.create!(address_digest: expected_digest(occupied))
      report = collecting_report
      allow(JourneyProfile).to receive(:draw_address).and_return(occupied)

      expect_atomic_failure(
        JourneyReport::Conflict,
        message: "Could not allocate a tracking address. Try again."
      ) { JourneyProfile.provision!(report, "Valid subscriber") }

      expect(JourneyProfile).to have_received(:draw_address).exactly(100).times
    end

    [ false, true ].each do |uniqueness|
      description = uniqueness ? "an unrelated label uniqueness violation" : "a non-collision profile-write failure"
      it "propagates #{description} and frees the unissued candidate", source_criterion: "EMA-10 AC5 and settled retry classification" do
        report = collecting_report
        address = candidate("rolled-back-candidate")
        label = "Injected failure"
        inject_profile_failure(label, uniqueness: uniqueness)
        allow(JourneyProfile).to receive(:draw_address).and_return(address)
        error_class = uniqueness ? ActiveRecord::RecordNotUnique : ActiveRecord::StatementInvalid
        before_counts = allocation_counts

        expect { JourneyProfile.provision!(report, label) }.to raise_error(error_class) do |error|
          expect(error.message).to include("acceptance: injected profile failure")
          expect(error).not_to be_a(ActiveRecord::RecordNotUnique) unless uniqueness
        end

        expect(allocation_counts).to eq(before_counts)
        expect(JourneyAddressReservation.exists?(address_digest: expected_digest(address))).to be(false)
        expect(JourneyProfile).to have_received(:draw_address).once

        _profile, recovered_address = allocate_one(report, "Recovered subscriber")
        expect(recovered_address).to eq(address)
      end
    end
  end

  describe "reservation lifetime" do
    %w[issued backfilled].each do |origin|
      %w[profile_destruction report_destruction report_withdrawal].each do |operation|
        it "retains a #{origin} digest after #{operation}", source_criterion: "EMA-10 AC2" do
          report = collecting_report
          occupied = candidate("manual-historical-name")
          fresh = candidate("after-retirement")
          allow(JourneyProfile).to receive(:draw_address).and_return(occupied)
          profile = if origin == "issued"
            JourneyProfile.provision!(report, "Original subscriber").first
          else
            legacy = legacy_profile(report, occupied)
            expect(JourneyAddressReservation.exists?(address_digest: expected_digest(occupied))).to be(false)
            quietly { migration.backfill }
            legacy
          end
          reservation = JourneyAddressReservation.find_by!(address_digest: expected_digest(occupied))
          reservation_attributes = reservation.attributes

          case operation
          when "profile_destruction" then profile.destroy!
          when "report_destruction" then report.destroy!
          when "report_withdrawal" then report.withdraw!
          end

          expect(reservation.reload.attributes).to eq(reservation_attributes)
          allow(JourneyProfile).to receive(:draw_address).and_return(occupied, fresh)
          destination = collecting_report(1, account: accounts(:other_account))
          _new_profile, address = allocate_one(destination, "Replacement subscriber")
          expect(address).to eq(fresh)
          expect(reservation.reload.attributes).to eq(reservation_attributes)
        end
      end
    end
  end

  context "with committed setup and separate database connections" do
    self.use_transactional_tests = false

    it "allocates distinct addresses after both reports draw the same candidate", source_criterion: "EMA-10 AC1" do
      reports = []
      threads = []
      arrivals = Queue.new
      releases = Queue.new
      attempts = Hash.new(0)
      mutex = Mutex.new
      shared = candidate("concurrent-shared-#{SecureRandom.hex(6)}")
      alternatives = 2.times.map { |index| candidate("concurrent-#{index}-#{SecureRandom.hex(6)}") }
      addresses = [ shared, *alternatives ]
      begin
        reports << collecting_report(10)
        reports << collecting_report(11, account: accounts(:other_account))
        before_counts = allocation_counts
        allow(JourneyProfile).to receive(:draw_address) do |domain|
          raise "Unexpected inbound domain: #{domain}" unless domain == "acceptance.example.test"
          index = Thread.current[:ema10_worker_index]
          attempt = mutex.synchronize { attempts[index] += 1 }
          if attempt == 1
            arrivals << index
            Timeout.timeout(10) { releases.pop }
            shared
          else
            alternatives.fetch(index)
          end
        end

        reports.each_with_index do |report, index|
          threads << Thread.new do
            Thread.current.report_on_exception = false
            Thread.current[:ema10_worker_index] = index
            ActiveRecord::Base.connection_pool.with_connection do |connection|
              connection.execute("SET statement_timeout = '10s'")
              begin
                backend = connection.select_value("SELECT pg_backend_pid()")
                profile, address = JourneyProfile.provision!(JourneyReport.find(report.id), "Concurrent subscriber")
                [ profile.id, address, backend ]
              ensure
                connection.execute("RESET statement_timeout")
              end
            end
          end
        end
        reached = Timeout.timeout(10) { 2.times.map { arrivals.pop } }
        expect(reached.sort).to eq([ 0, 1 ])
        2.times { releases << true }
        threads.each { |thread| raise "Concurrent provisioning timed out" unless thread.join(15) }
        results = threads.map(&:value)

        expect(results.map(&:last).uniq.length).to eq(2)
        expect(results.map { |result| result[1] }.uniq.length).to eq(2)
        expect(allocation_counts).to eq(before_counts.map { |count| count + 2 })
        expect(attempts.values.sort).to eq([ 1, 2 ])
        results.each do |profile_id, address, _backend|
          expect(JourneyProfile.find(profile_id).address_digest).to eq(expected_digest(address))
          expect(JourneyAddressReservation.where(address_digest: expected_digest(address)).count).to eq(1)
        end
      ensure
        2.times { releases << true }
        threads.each do |thread|
          thread.kill if thread.alive?
          begin
            thread.join(5)
          rescue StandardError
            # A worker exception propagates from the main join/value above.
            # Its second propagation must not skip committed-row cleanup.
            nil
          end
        end
        begin
          reports.reverse_each { |report| report.destroy! if report.persisted? }
        ensure
          JourneyAddressReservation.where(address_digest: addresses.map { |address| expected_digest(address) }).find_each(&:destroy!)
        end
      end
    end
  end

  describe "the real migration and repeatable data backfill" do
    # Clone actual legacy report/profile layouts without their unique indexes.
    # Events keep every real column, but omit constraints to avoid inventing
    # event-validation requirements absent from the supplied public manifest.
    # App models are never used while the search path points at these tables.
    def with_populated_legacy_schema
      collecting = collecting_report(20)
      withdrawn = collecting_report(21)
      profiles = [
        legacy_profile(collecting, candidate("manual-old-first"), label: "Collecting legacy"),
        legacy_profile(withdrawn, candidate("manual-old-second"), label: "Withdrawn legacy"),
        legacy_profile(collecting, candidate("manual-old-third"), label: "Repeated digest")
      ]
      withdrawn.withdraw!
      ActiveRecord::Base.connection_pool.with_connection do |connection|
        schema = "ema10_legacy_#{SecureRandom.hex(8)}"
        quoted_schema = connection.quote_table_name(schema)
        original_path = connection.select_value("SHOW search_path")
        connection.execute("CREATE SCHEMA #{quoted_schema}")
        %w[journey_reports journey_profiles].each do |table|
          quoted_table = connection.quote_table_name(table)
          connection.execute("CREATE TABLE #{quoted_schema}.#{quoted_table} (LIKE public.#{quoted_table} INCLUDING DEFAULTS)")
        end
        connection.execute("CREATE TABLE #{quoted_schema}.journey_events AS SELECT * FROM public.journey_events WITH NO DATA")
        connection.execute(<<~SQL)
          INSERT INTO #{quoted_schema}.journey_reports
          SELECT * FROM public.journey_reports WHERE id IN (#{collecting.id}, #{withdrawn.id})
        SQL
        connection.execute(<<~SQL)
          INSERT INTO #{quoted_schema}.journey_profiles
          SELECT * FROM public.journey_profiles WHERE id IN (#{profiles.map(&:id).join(', ')})
        SQL
        connection.execute(<<~SQL)
          UPDATE #{quoted_schema}.journey_profiles
          SET address_digest = #{connection.quote(profiles.first.address_digest)} WHERE id = #{profiles.last.id}
        SQL
        # The manifest does not name the event foreign-key attributes. Adapt
        # fixture setup to the real column layout without asserting that layout.
        event_columns = connection.columns("#{schema}.journey_events").map(&:name)
        [ [ collecting, profiles.first ], [ withdrawn, profiles.second ] ].each_with_index do |(report, profile), index|
          attributes = {
            "id" => 101 + index,
            "journey_report_id" => report.id,
            "report_id" => report.id,
            "journey_profile_id" => profile.id,
            "profile_id" => profile.id,
            "subject" => "Synthetic evidence #{index}",
            "occurred_at" => Time.current
          }.slice(*event_columns)
          columns = attributes.keys.map { |column| connection.quote_column_name(column) }.join(", ")
          values = attributes.values.map { |value| connection.quote(value) }.join(", ")
          connection.execute("INSERT INTO #{quoted_schema}.journey_events (#{columns}) VALUES (#{values})")
        end
        begin
          connection.execute("SET LOCAL search_path TO #{quoted_schema}, public")
          yield connection, schema
        ensure
          connection.execute("SET LOCAL search_path TO #{original_path}")
        end
      end
    end

    def table_snapshot(connection, table)
      connection.select_all("SELECT * FROM #{table} ORDER BY id").to_a
    end

    it "backfills all distinct digests, preserves evidence, and refuses destructive rollback", source_criterion: "EMA-10 AC3" do
      migrator = migration
      with_populated_legacy_schema do |connection, schema|
        profiles_before = table_snapshot(connection, "#{schema}.journey_profiles")
        events_before = table_snapshot(connection, "#{schema}.journey_events")
        reports_before = table_snapshot(connection, "#{schema}.journey_reports")
        public_reservations_before = table_snapshot(connection, "public.journey_address_reservations")
        expected = profiles_before.map { |profile| profile.fetch("address_digest") }.uniq.sort

        quietly { migrator.migrate(:up) }

        actual = connection.select_values("SELECT address_digest FROM #{schema}.journey_address_reservations ORDER BY address_digest")
        expect(actual).to eq(expected)
        expect(table_snapshot(connection, "#{schema}.journey_profiles")).to eq(profiles_before)
        expect(table_snapshot(connection, "#{schema}.journey_events")).to eq(events_before)
        expect(table_snapshot(connection, "#{schema}.journey_reports")).to eq(reports_before)

        orphan_digest = expected_digest(candidate("previously-deleted-profile"))
        connection.execute(<<~SQL)
          INSERT INTO #{schema}.journey_address_reservations (address_digest)
          VALUES (#{connection.quote(orphan_digest)})
        SQL
        reservations_before_repeat = table_snapshot(connection, "#{schema}.journey_address_reservations")
        quietly { migrator.backfill }
        quietly { migrator.backfill }
        expect(table_snapshot(connection, "#{schema}.journey_address_reservations")).to eq(reservations_before_repeat)

        expect { quietly { migrator.migrate(:down) } }.to raise_error(ActiveRecord::IrreversibleMigration)
        expect(table_snapshot(connection, "#{schema}.journey_address_reservations")).to eq(reservations_before_repeat)
        expect(table_snapshot(connection, "#{schema}.journey_profiles")).to eq(profiles_before)
        expect(table_snapshot(connection, "#{schema}.journey_events")).to eq(events_before)
        expect(table_snapshot(connection, "public.journey_address_reservations")).to eq(public_reservations_before)
      end
    end

    it "rolls back the new table when the migration transaction cannot backfill", source_criterion: "EMA-10 AC3 and settled migration atomicity" do
      migrator = migration
      with_populated_legacy_schema do |connection, schema|
        connection.execute("ALTER TABLE #{schema}.journey_profiles ALTER COLUMN address_digest DROP NOT NULL")
        connection.execute("UPDATE #{schema}.journey_profiles SET address_digest = NULL")
        profiles_before = table_snapshot(connection, "#{schema}.journey_profiles")
        events_before = table_snapshot(connection, "#{schema}.journey_events")

        expect do
          connection.transaction(requires_new: true) { quietly { migrator.migrate(:up) } }
        end.to raise_error(ActiveRecord::NotNullViolation)

        expect(connection.select_value("SELECT to_regclass('#{schema}.journey_address_reservations')")).to be_nil
        expect(table_snapshot(connection, "#{schema}.journey_profiles")).to eq(profiles_before)
        expect(table_snapshot(connection, "#{schema}.journey_events")).to eq(events_before)
      end
    end
  end
end
