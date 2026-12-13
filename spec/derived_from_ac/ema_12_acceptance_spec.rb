require "rails_helper"
require "concurrent"
require "digest"
require "stringio"

# Independent EMA-12 acceptance coverage; sources are marked on each example.
# Reuses AuthenticationHelpers and the account/user fixtures. No supplied shared
# harness or journey fixture covers provisioning, logs or concurrent HTTP clients.
# Background jobs stay queued in rails_helper's test adapter; none are performed.
# The publication guide is reviewed as documentation, not read as source here.
RSpec.describe "EMA-12 journey tracking addresses", type: :request do
  fixtures :accounts, :users

  let(:staff) { users(:admin_user) }
  let(:headers) { { "Authorization" => "Bearer #{staff.generate_api_key!}" } }
  let(:report) { create_report }

  around do |example|
    names = ["JOURNEY_INBOUND_DOMAIN", "POSTMARK_INBOUND_SECRET"]
    previous = names.to_h { |name| [name, ENV[name]] }
    ENV["JOURNEY_INBOUND_DOMAIN"] = "inbox.example"
    ENV["POSTMARK_INBOUND_SECRET"] = "ema-12-synthetic-secret"
    example.run
  ensure
    previous.each do |name, value|
      if value.nil?
        ENV.delete(name)
      else
        ENV[name] = value
      end
    end
  end

  def create_report(week_of: Date.new(2040, 1, 1).beginning_of_week)
    JourneyReport.create!(
      account: staff.account,
      brand: "Synthetic Outfitters",
      week_of: week_of,
      slug: "ema-12-#{SecureRandom.hex(12)}",
      status: "collecting"
    )
  end

  def digest_for(address)
    Digest::SHA256.hexdigest(address.strip.downcase)
  end

  def allocation_counts
    [JourneyProfile.count, JourneyAddressReservation.count]
  end

  def provision(label: "Newsletter reader")
    post "/api/v1/journeys/#{report.id}/profile",
      params: { label: label }, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    body = response.parsed_body
    expect(body.keys).to contain_exactly("ok", "result")
    expect(body.fetch("ok")).to be true
    result = body.fetch("result")
    expect(result.keys).to contain_exactly("id", "label", "address")
    expect(result.fetch("id")).to be_a(Integer)
    expect(result.fetch("label")).to eq(label)
    result
  end

  def expect_readable_address(address, domain: "inbox.example")
    match = /\A([a-z]+)-([a-z]+)@#{Regexp.escape(domain)}\z/.match(address)
    expect(match).not_to be_nil
    first, second = match.captures
    expect(Journeys::AddressWords::WORDS).to include(first, second)
    expect(first).not_to eq(second)
  end

  def capture_request_log
    output = StringIO.new
    captured = ActiveSupport::Logger.new(output)
    previous_levels = Rails.logger.broadcasts.map { |logger| [logger, logger.level] }
    Rails.logger.broadcast_to(captured)
    Rails.logger.level = Logger::DEBUG
    yield
    output.string
  ensure
    Rails.logger.stop_broadcasting_to(captured) if captured
    previous_levels&.each { |logger, level| logger.level = level }
  end

  def deliver(recipient, message_id)
    post "/webhooks/postmark", params: {
      OriginalRecipient: recipient,
      MessageID: message_id,
      Subject: "Your receipt",
      TextBody: "Your order is ready."
    }, headers: {
      "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials(
        "postmark", ENV.fetch("POSTMARK_INBOUND_SECRET")
      )
    }, as: :json
    expect(response).to have_http_status(:ok)
  end

  describe "POST /api/v1/journeys/:id/profile" do
    context "as staff" do
      # Source: EMA-12 AC1. No generation or vocabulary stubs.
      it "returns exactly two different vocabulary words at the normalized domain", aggregate_failures: false do
        ENV["JOURNEY_INBOUND_DOMAIN"] = "  INBOX.EXAMPLE  "
        report
        before_counts = allocation_counts

        result = provision

        expect_readable_address(result.fetch("address"))
        expect(allocation_counts).to eq(before_counts.map { |count| count + 1 })
        profile = report.profiles.find(result.fetch("id"))
        expect(profile.address_digest).to eq(digest_for(result.fetch("address")))
      end

      # Source: EMA-12 AC2. Empty logs cannot satisfy the privacy check.
      it "discloses the address once and excludes it from request logs and later reads", aggregate_failures: false do
        report
        headers
        result = nil
        log = capture_request_log { result = provision }
        address = result.fetch("address")
        local_part = address.split("@").first

        expect(response.headers.fetch("Cache-Control")).to eq("private, no-store")
        expect(log).to match(%r{POST.*?/api/v1/journeys/#{report.id}/profile})
        expect(log).to match(/Completed 200\b/)
        expect(log.downcase).not_to include(address.downcase, local_part.downcase)

        get "/api/v1/journeys", headers: headers, as: :json
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.fetch("ok")).to be true
        expect(response.body.downcase).not_to include(address.downcase, local_part.downcase)

        get "/api/v1/journeys/#{report.id}", headers: headers, as: :json
        expect(response).to have_http_status(:ok)
        expect(response.body.downcase).not_to include(address.downcase, local_part.downcase)
        expect(response.parsed_body.fetch("result").fetch("profiles")).to eq([
          { "id" => result.fetch("id"), "label" => result.fetch("label") }
        ])
      end

      # Source: EMA-12 AC3 (manual reservation). Only the declared draw seam is forced.
      it "redraws when a manually reserved pair is drawn", aggregate_failures: false do
        reserved_address = "maple-lantern@inbox.example"
        reservation = JourneyAddressReservation.create!(address_digest: digest_for(reserved_address))
        original_reservation = reservation.attributes
        report
        before_counts = allocation_counts
        first_draw = true
        allow(JourneyProfile).to receive(:draw_address).and_wrap_original do |original, domain|
          if first_draw
            first_draw = false
            reserved_address
          else
            original.call(domain)
          end
        end

        result = provision

        address = result.fetch("address")
        expect_readable_address(address)
        expect(address).not_to eq(reserved_address)
        expect(JourneyProfile).to have_received(:draw_address).at_least(:twice)
        expect(reservation.reload.attributes).to eq(original_reservation)
        expect(allocation_counts).to eq(before_counts.map { |count| count + 1 })
        profile = report.profiles.find(result.fetch("id"))
        expect(profile.address_digest).to eq(digest_for(address))
        expect(JourneyAddressReservation.where(address_digest: digest_for(address)).count).to eq(1)
      end

      # Source: EMA-12 AC4. One already-reserved vocabulary pair is drawn 100 times.
      it "returns the exact exhaustion response without either allocation write", aggregate_failures: false do
        address = "maple-lantern@inbox.example"
        JourneyAddressReservation.create!(address_digest: digest_for(address))
        report
        before_counts = allocation_counts
        allow(JourneyProfile).to receive(:draw_address).and_return(address)

        post "/api/v1/journeys/#{report.id}/profile",
          params: { label: "Newsletter reader" }, headers: headers, as: :json

        expect(response).to have_http_status(:conflict)
        expect(response.parsed_body).to eq(
          "ok" => false,
          "error" => "Could not allocate a tracking address. Try again."
        )
        expect(JourneyProfile).to have_received(:draw_address).with("inbox.example").exactly(100).times
        expect(allocation_counts).to eq(before_counts)
      end
    end

    context "as staff on two committed collecting reports" do
      self.use_transactional_tests = false

      # Source: EMA-12 AC3 (concurrency). No shared connection or HTTP session.
      # The unique synthetic domain bounds cleanup to this example's allocations.
      it "resolves a shared first draw into distinct addresses and permanent reservations", aggregate_failures: false do
        threads = []
        reports = []
        candidates = []
        existing_reservation_ids = []
        original_key = staff.attributes.slice("api_key_digest", "api_key_prefix", "api_key_created_at")
        shared_headers = { "Authorization" => "Bearer #{staff.generate_api_key!}" }
        domain = "race-#{SecureRandom.hex(12)}.inbox.example"
        ENV["JOURNEY_INBOUND_DOMAIN"] = domain
        words = Journeys::AddressWords::WORDS.first(3)
        candidates = [
          "#{words[0]}-#{words[1]}@#{domain}",
          "#{words[1]}-#{words[2]}@#{domain}",
          "#{words[2]}-#{words[0]}@#{domain}"
        ]
        digests = candidates.map { |address| digest_for(address) }
        existing_reservation_ids = JourneyAddressReservation.where(address_digest: digests).pluck(:id)
        2.times do |index|
          reports << create_report(week_of: Date.new(2040, 1, 1).beginning_of_week + index.weeks)
        end
        report_ids = reports.map(&:id)
        before_counts = allocation_counts
        barrier = Concurrent::CyclicBarrier.new(2)
        draws = [0, 0]
        allow(JourneyProfile).to receive(:draw_address) do |_domain|
          worker = Thread.current[:ema_12_worker]
          raise "Allocation ran outside its request worker" if worker.nil?

          draws[worker] += 1
          if draws[worker] == 1
            raise "Concurrent first draws did not meet within 10 seconds" unless barrier.wait(10)

            candidates.first
          else
            candidates.fetch(worker + 1)
          end
        end

        2.times do |index|
          threads << Thread.new do
            Thread.current[:ema_12_worker] = index
            ActiveRecord::Base.connection_pool.with_connection do
              client = ActionDispatch::Integration::Session.new(Rails.application)
              client.post "/api/v1/journeys/#{report_ids.fetch(index)}/profile",
                params: { label: "Concurrent reader" }, headers: shared_headers, as: :json
              [client.response.status, client.response.parsed_body]
            end
          end
        end
        threads.each do |thread|
          expect(thread.join(15)).to equal(thread), "Concurrent provisioning exceeded its bounded wait"
        end
        results = threads.map(&:value)
        expect(results.map(&:first)).to eq([Rack::Utils.status_code(:ok)] * 2)
        allocations = results.map { |_status, body| body.fetch("result") }
        addresses = allocations.map { |allocation| allocation.fetch("address") }
        expect(addresses.uniq.length).to eq(2)
        expect(addresses).to include(candidates.first)
        expect(draws).to all(be >= 1)
        expect(draws.sum).to be >= 3
        expect(allocation_counts).to eq(before_counts.map { |count| count + 2 })
        allocations.each_with_index do |allocation, index|
          address = allocation.fetch("address")
          expect_readable_address(address, domain: domain)
          profile = reports.fetch(index).profiles.find(allocation.fetch("id"))
          expect(profile.address_digest).to eq(digest_for(address))
          expect(JourneyAddressReservation.where(address_digest: digest_for(address)).count).to eq(1)
        end
      ensure
        begin
          threads&.each { |thread| thread.kill if thread.alive? }
          threads&.each do |thread|
            begin
              thread.join(5)
            rescue StandardError
              nil # The main join above already reported a worker failure.
            end
          end
          begin
            reports&.each { |created_report| created_report.destroy! if created_report.persisted? }
          ensure
            if candidates&.any?
              JourneyAddressReservation.where(address_digest: candidates.map { |address| digest_for(address) })
                .where.not(id: existing_reservation_ids).each(&:destroy!)
            end
          end
        ensure
          staff.update_columns(original_key) if original_key
        end
      end
    end
  end

  describe "POST /webhooks/postmark" do
    context "with synthetic Postmark authentication" do
      # Source: EMA-12 AC5. Materialize the legacy fixture before unstubbed generation.
      it "routes new and legacy aliases, normalizes recipients and deduplicates retries", aggregate_failures: false do
        legacy_address = "ei-0123456789abcdef0123456789abcdef@inbox.example"
        legacy = report.profiles.create!(label: "Legacy reader", address_digest: digest_for(legacy_address))
        result = provision
        address = result.fetch("address")
        profile = report.profiles.find(result.fetch("id"))
        expect_readable_address(address)

        deliver(address, "ema-12-first")
        deliver(address, "ema-12-second")
        expect(profile.events.email.count).to eq(2)
        deliver(address, "ema-12-first")
        expect(profile.events.email.count).to eq(2)

        deliver("  #{address.upcase}  ", "ema-12-third")
        expect(profile.events.email.count).to eq(3)
        deliver(legacy_address, "ema-12-first")
        expect(legacy.events.email.count).to eq(1)
        expect(profile.events.email.count).to eq(3)
      end
    end
  end

  describe "GET /support" do
    context "as a signed-in operator" do
      # Source: EMA-12 settled guidance and the public interface manifest.
      it "explains the readable format, one-time storage and single-signup use", aggregate_failures: false do
        sign_in_as(staff)

        get "/support"

        expect(response).to have_http_status(:ok)
        api = Nokogiri::HTML5(response.body).at_css("section#api")
        expect(api).not_to be_nil
        text = api.text.squish
        expect(text).to include(
          "A journey tracking address is two different words joined by one hyphen, at the inbound domain.",
          "The address is shown once. Save it in restricted operator or agent storage.",
          "Use one profile and its address for one website signup and all of that signup's follow-up mail.",
          "A tracking address is routing information, never authentication.",
          "Authorization: Bearer", "/api/v1", "/.well-known/agent.json",
          "/api/v1/openapi", "/llms.txt", "/api/v1/me"
        )
        expect(api.css("a").map { |link| link["href"] }).to include(settings_api_key_path)
      end
    end
  end
end
