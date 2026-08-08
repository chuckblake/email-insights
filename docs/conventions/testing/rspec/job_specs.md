---
title: Job Specs
description: Testing background job logic with perform_now and verifying queuing behavior
category: convention
applies_to: [rspec, testing, background-jobs]
last_updated: 2026-03-16
---


# Job Specs

Test your job logic, not Rails infrastructure. ActiveJob has its own test suite.

---

## 1. Always Use perform_now for Logic Tests

Call `perform_now` to run synchronously. Reserve `perform_later` for queuing tests only.

**Good:**
```ruby
RSpec.describe ProcessOrderJob, type: :job do
  it "processes the order" do
    order = orders(:pending)
    ProcessOrderJob.perform_now(order)
    expect(order.reload.status).to eq("processed")
  end
end
```

**Bad:**
```ruby
it "processes the order" do
  ProcessOrderJob.perform_later(orders(:pending))
  # Job was enqueued but never ran -- assertion FAILS
  expect(orders(:pending).reload.status).to eq("processed")
end
```

If you must execute enqueued jobs: `perform_enqueued_jobs { ProcessOrderJob.perform_later(order) }`.

---

## 2. Always Separate Queuing Tests from Logic Tests

**Good:**
```ruby
describe "queuing" do
  it "enqueues on the correct queue" do
    expect {
      ProcessOrderJob.perform_later(orders(:pending))
    }.to have_enqueued_job.on_queue("orders")
  end

  it "schedules for later" do
    expect {
      ProcessOrderJob.set(wait: 5.minutes).perform_later(orders(:pending))
    }.to have_enqueued_job.at(5.minutes.from_now)
  end
end
```

**Bad:**
```ruby
it "enqueues on orders queue and processes correctly" do
  expect { ProcessOrderJob.perform_later(orders(:pending)) }.to have_enqueued_job.on_queue("orders")
  perform_enqueued_jobs
  expect(orders(:pending).reload.status).to eq("processed")  # two concerns in one test
end
```

---

## 3. Always Stub External Services

Never let a test hit a real network endpoint.

**Good:**
```ruby
before do
  allow(InventoryApi).to receive(:fetch_stock)
    .with(product.sku).and_return({ quantity: 42 })
end

it "updates stock from external API" do
  SyncInventoryJob.perform_now(product)
  expect(product.reload.stock_quantity).to eq(42)
end
```

---

## 4. Always Use Time Helpers for Time-Dependent Logic

Use `freeze_time` or `travel_to`. Without them, tests that pass at 2pm break at midnight.

**Good:**
```ruby
it "expires accounts past their trial end date" do
  freeze_time do
    ExpireTrialsJob.perform_now
    expect(accounts(:trial_ending_today).reload.status).to eq("expired")
  end
end

it "does not expire accounts with time remaining" do
  travel_to Date.new(2025, 1, 1) do
    ExpireTrialsJob.perform_now
    expect(accounts(:trial_ending_next_month).reload.status).to eq("trialing")
  end
end
```

---

## 5. Queue and Scheduling Matchers Reference

```ruby
expect { MyJob.perform_later }.to have_enqueued_job.on_queue("default")
expect { MyJob.perform_later(user) }.to have_enqueued_job.with(user)
expect { MyJob.set(wait: 1.hour).perform_later }.to have_enqueued_job.at(1.hour.from_now)
expect { 3.times { MyJob.perform_later } }.to have_enqueued_job(MyJob).exactly(3).times
```

---

## 6. Always Test Error Handling and Retries

Stub `sleep` when retry logic includes backoff delays.

**Good:**
```ruby
before { allow_any_instance_of(RetryableJob).to receive(:sleep) }

it "retries on transient failure" do
  allow(ExternalApi).to receive(:call).and_raise(Net::ReadTimeout)
  expect {
    perform_enqueued_jobs { RetryableJob.perform_later }
  }.to raise_error(Net::ReadTimeout)
  expect(ExternalApi).to have_received(:call).exactly(3).times
end
```

---

## 7. Always Test discard_on Paths

Verify jobs using `discard_on ActiveRecord::RecordNotFound` silently drop when the record is gone.

```ruby
it "discards when record not found" do
  expect { ProcessPaymentJob.perform_now(999) }.not_to raise_error
end

it "does not process anything for missing records" do
  expect(PaymentGateway).not_to receive(:charge)
  ProcessPaymentJob.perform_now(999)
end
```

---

## 8. Coordinator Jobs: Test Enqueuing, Not Execution

When a parent job enqueues child jobs, test each layer separately.

**Good:**
```ruby
it "enqueues a child job for each pending order" do
  expect {
    BatchProcessJob.perform_now
  }.to have_enqueued_job(ProcessOrderJob).exactly(Order.pending.count).times
end
```

**Bad:**
```ruby
it "processes all pending orders" do
  perform_enqueued_jobs { BatchProcessJob.perform_later }
  # Runs coordinator AND every child. Slow, conflated, impossible to diagnose.
end
```

---

## 9. Batch Processing: Use Minimal Test Data

Use N+1 records to prove batch boundaries, not N+100.

**Good:**
```ruby
it "processes records in batches of 100" do
  create_import_records(count: 101)
  expect(ExternalApi).to receive(:bulk_import).twice
  ImportRecordsJob.perform_now
end
```

---

## 10. Chain of Jobs: Test Each Link Independently

**Good:**
```ruby
it "enqueues step two on success" do
  expect {
    StepOneJob.perform_now(workflows(:active))
  }.to have_enqueued_job(StepTwoJob).with(workflows(:active))
end

it "does not enqueue step two on failure" do
  allow(StepOneService).to receive(:call).and_raise(StandardError)
  expect {
    StepOneJob.perform_now(workflows(:active)) rescue nil
  }.not_to have_enqueued_job(StepTwoJob)
end
```

---

## Anti-Patterns Summary

| Anti-Pattern                    | Fix                                          |
|---------------------------------|----------------------------------------------|
| `perform_later` to test logic   | Use `perform_now`                            |
| No external service stubs       | Stub all external calls                      |
| No `sleep` stub on retry tests  | `allow(...).to receive(:sleep)`              |
| Coordinator runs child jobs     | Test each layer separately                   |
| Oversized test data for batches | Use N+1 to prove batch boundaries            |
| Full chain in one spec          | Test each link independently                 |
| No discard/error handling tests | Test every discard/retry path                |

---

## Quality Checklist

- [ ] Logic tests use `perform_now`
- [ ] Queuing tests are separate from logic tests
- [ ] All external services stubbed
- [ ] Time-dependent behavior uses `freeze_time` or `travel_to`
- [ ] Retry behavior tested with `sleep` stubbed
- [ ] `discard_on` paths tested to not raise
- [ ] Coordinator jobs test enqueuing, not child execution
- [ ] Batch tests use minimal data (N+1)
- [ ] Job chains test each link independently
- [ ] No tests verify Rails job infrastructure
