---
title: Isolation Patterns
description: When and how to use test doubles, stubs, and mocks to isolate external dependencies
category: convention
applies_to: [rspec, testing, mocking, isolation]
last_updated: 2026-03-16
---


# Isolation Patterns

---

## When to Isolate vs When to Use Real Objects

| Isolate (stub/mock)                    | Use real objects                          |
|----------------------------------------|-------------------------------------------|
| External APIs (Stripe, GitHub)         | ActiveRecord operations (use fixtures)    |
| Randomness (`SecureRandom`, `rand`)    | Cheap internal collaborators              |
| Time-dependent logic                   | Rails internals (`params`, `request`)     |
| Rare error paths (timeouts, disk full) | Anything fast and deterministic           |
| Slow collaborators (file I/O, HTTP)    |                                           |

**Rule:** If your test runs in milliseconds without a stub, you do not need a stub.

---

## 1. Always Use Verifying Doubles

Never use plain `double`. Always use `instance_double` or `class_double` -- they verify the stubbed method exists on the real class.

**Good:**
```ruby
let(:gateway) { instance_double(PaymentGateway) }
allow(gateway).to receive(:charge).and_return(success: true)
```

**Bad:**
```ruby
let(:gateway) { double("PaymentGateway") }
allow(gateway).to receive(:chrage).and_return(success: true)  # typo undetected
```

| Double type      | Verifies against | Use when                    |
|------------------|------------------|-----------------------------|
| `instance_double`| Instance methods | Default choice              |
| `class_double`   | Class methods    | Stubbing `.find`, `.create` |
| `double`         | Nothing          | Never use                   |

---

## 2. Always Prefer the Spy Pattern

Set up the allowance first, exercise the code, then verify. This reads in natural order: setup, exercise, verify.

**Good:**
```ruby
let(:notifier) { instance_double(SlackNotifier) }
before { allow(notifier).to receive(:send_alert) }

it "alerts Slack on failure" do
  DeployService.new(notifier: notifier).run(broken_config)
  expect(notifier).to have_received(:send_alert).with("deploy failed")
end
```

**Bad:**
```ruby
expect(notifier).to receive(:send_alert).with("deploy failed")  # setup reads like assertion
service.run(broken_config)
```

---

## 3. Always Use VCR for External HTTP Calls

VCR records real HTTP interactions to cassette files and replays them. The generator configures `spec/support/vcr.rb`.

### Tag with :vcr for automatic cassettes

```ruby
it "fetches user data", :vcr do
  result = GitHubApi.fetch_user("octocat")
  expect(result[:login]).to eq("octocat")
end
```

### Named cassettes for sharing

```ruby
VCR.use_cassette("github/fetch_octocat") do
  result = GitHubApi.fetch_user("octocat")
end
```

### Always filter secrets in spec/support/vcr.rb

```ruby
VCR.configure do |config|
  config.filter_sensitive_data("<GITHUB_TOKEN>") { ENV["GITHUB_TOKEN"] }
  config.filter_sensitive_data("<STRIPE_KEY>") { ENV["STRIPE_SECRET_KEY"] }
end
```

---

## 4. Use WebMock for Forced Error Responses

When you need a specific error code or timeout that VCR cannot produce:

```ruby
it "handles a 503 from the provider" do
  stub_request(:post, "https://api.example.com/charge")
    .to_return(status: 503, body: "Service Unavailable")
  expect { gateway.charge(100) }.to raise_error(Gateway::Unavailable)
end
```

---

## 5. Always Use travel_to or freeze_time for Time

Never stub `Time.now` globally -- it leaks across tests.

**Good:**
```ruby
it "expires after 24 hours" do
  token = Token.create!
  travel_to 25.hours.from_now do
    expect(token).to be_expired
  end
end

it "sets created_at to now" do
  freeze_time do
    record = Record.create!
    expect(record.created_at).to eq(Time.current)
  end
end
```

**Bad:**
```ruby
before { allow(Time).to receive(:now).and_return(Time.new(2025, 1, 1)) }  # pollutes other tests
```

---

## 6. Always Prefer Dependency Injection Over Global Stubbing

Constructor injection makes dependencies explicit and avoids global state manipulation.

**Good:**
```ruby
class PaymentService
  def initialize(gateway: PaymentGateway.new)
    @gateway = gateway
  end
end

# In test:
gateway = instance_double(PaymentGateway, charge: true)
service = PaymentService.new(gateway: gateway)
```

**Bad:**
```ruby
allow(PaymentGateway).to receive(:new).and_return(fake_gateway)  # global stub
```

---

## 7. Use Partial Doubles Sparingly

Stub at most one or two methods on a real object. More than that means you should inject a full double.

```ruby
it "retries on timeout" do
  real_client = HttpClient.new
  allow(real_client).to receive(:get).and_raise(Timeout::Error).once
  allow(real_client).to receive(:get).and_call_original
  expect(real_client.get("/data")).to be_present
end
```

---

## Anti-Patterns

| Anti-Pattern                         | Fix                                              |
|--------------------------------------|--------------------------------------------------|
| `allow_any_instance_of`             | Inject dependency, use `instance_double`          |
| `double("Name")` without class      | Use `instance_double(ClassName)`                  |
| Asserting exact call order (`.ordered`) | Assert outcomes, not internal sequence         |
| Stubs in `before(:all)`             | Scope to `before(:each)` or individual examples   |
| Mocking ActiveRecord (`.find`, `.save`) | Use real database with fixtures               |
| `allow(Time).to receive(:now)`      | Use `travel_to` or `freeze_time`                  |

---

## Quality Checklist

- [ ] Every double is a verifying double (`instance_double` or `class_double`)
- [ ] No `allow_any_instance_of` calls
- [ ] No plain `double("Name")` without verification
- [ ] External HTTP uses VCR cassettes or WebMock stubs
- [ ] VCR cassettes filter all secrets (`filter_sensitive_data`)
- [ ] Time-dependent tests use `travel_to` or `freeze_time`
- [ ] Dependencies injected via constructor where possible
- [ ] Stubs scoped to `before(:each)` or individual examples
- [ ] ActiveRecord operations hit real database, not mocks
- [ ] Tests assert outcomes, not internal call sequences
- [ ] Partial doubles on at most 1-2 methods per object
