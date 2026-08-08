---
title: Mailer Specs
description: Unit testing mailers — verifying headers, body content, and delivery behavior without sending email
category: convention
applies_to: [rspec, testing, mailers, email]
last_updated: 2026-03-16
---


# Mailer Specs

Test what your emails say and who they reach. Mailer specs are fast unit tests -- no real emails sent.

---

## 1. Always Clear Deliveries and Configure URL Options

```ruby
# config/environments/test.rb (generator handles this)
config.action_mailer.delivery_method = :test
config.action_mailer.default_url_options = { host: "localhost", port: 3000 }
```

Without `default_url_options`, any URL helper in a mailer template raises `ActionView::Template::Error`.

```ruby
RSpec.describe UserMailer, type: :mailer do
  before { ActionMailer::Base.deliveries.clear }
end
```

Without clearing deliveries, counts from previous specs leak in and cause flaky failures.

---

## 2. Always Test Headers: to, from, subject

**Good:**
```ruby
describe "#welcome" do
  let(:user) { users(:alice) }
  let(:mail) { described_class.welcome(user) }

  it "sends to the user's email" do
    expect(mail.to).to eq([user.email])
  end

  it "sends from the support address" do
    expect(mail.from).to eq(["support@example.com"])
  end

  it "has the correct subject" do
    expect(mail.subject).to eq("Welcome to Our App")
  end
end
```

**Bad -- hard-coded email, testing nil values:**
```ruby
expect(mail.to).to eq(["alice@example.com"])  # breaks if fixture changes
expect(mail.cc).to be_nil  # testing nil adds no value
```

When a mailer copies someone, test it:

```ruby
it "copies the account manager" do
  expect(mail.cc).to eq([order.account.manager_email])
end
```

---

## 3. Assert Body Content with include, Never Exact HTML

**Good:**
```ruby
it "greets the user by first name" do
  expect(mail.body.encoded).to include("Hi #{user.first_name}")
end

it "includes the dashboard link" do
  expect(mail.body.encoded).to include(dashboard_url)
end
```

**Bad:**
```ruby
expect(mail.body.encoded).to eq('<html><body>...')  # breaks on every template change
expect(mail.body.encoded).to include('class="btn-primary"')  # CSS is a view concern
```

---

## 4. Always Test Both Parts of Multipart Emails

For multipart emails, `mail.body.encoded` returns raw MIME -- unreliable for string matching. Dig into `mail.parts`.

**Good:**
```ruby
it "sends as multipart with HTML and text" do
  expect(mail.parts.map(&:content_type)).to include(
    a_string_matching(/text\/html/),
    a_string_matching(/text\/plain/)
  )
end

it "includes the headline in the HTML part" do
  html = mail.parts.find { |p| p.content_type.include?("text/html") }
  expect(html.body.encoded).to include("<h1>Notification</h1>")
end
```

---

## 5. Parameterized Mailers -- Use .with() Before the Action

```ruby
let(:mail) { described_class.with(account: account).summary }

it "sends to the account owner" do
  expect(mail.to).to eq([account.owner.email])
end
```

For delivery assertions:

```ruby
it "enqueues a parameterized email" do
  expect {
    AccountMailer.with(account: account).summary.deliver_later
  }.to have_enqueued_mail(AccountMailer, :summary)
end
```

---

## 6. Test Delivery at the Right Layer

| Layer        | What to test                        | Method                    |
|--------------|-------------------------------------|---------------------------|
| Mailer spec  | Email object (headers, body)        | `described_class.welcome(user)` |
| Request/job  | Email gets enqueued                 | `have_enqueued_mail`      |
| System spec  | Never test email delivery           | --                        |

**Good -- request spec:**
```ruby
it "enqueues a welcome email on signup" do
  expect {
    post registrations_path, params: { user: valid_attributes }
  }.to have_enqueued_mail(UserMailer, :welcome)
end
```

**Bad -- checking deliveries in request spec:**
```ruby
expect(ActionMailer::Base.deliveries.last.subject).to eq("Welcome")  # use have_enqueued_mail
```

---

## 7. Always Test Conditional/Guard Clauses with NullMail

When a mailer bails out for missing recipients, verify the guard.

```ruby
it "does not send when no recipient is available" do
  account.update!(user: nil, contact_email: nil)
  mail = described_class.completed(comparison)
  expect(mail.message).to be_a(ActionMailer::Base::NullMail)
end
```

---

## 8. Test Attachments by Filename and Content Type

**Good:**
```ruby
it "attaches the PDF report" do
  expect(mail.attachments.count).to eq(1)
  expect(mail.attachments.first.filename).to eq("report.pdf")
  expect(mail.attachments.first.content_type).to include("application/pdf")
end
```

**Bad:**
```ruby
expect(mail.attachments.first.body.encoded).to eq(File.read("spec/fixtures/files/report.pdf"))
```

---

## 9. Test I18n with Resolved Strings, Not Translation Keys

```ruby
it "uses the localized subject" do
  I18n.with_locale(:es) do
    mail = described_class.welcome(user)
    expect(mail.subject).to eq("Bienvenido a nuestra app")
  end
end
```

**Bad:**
```ruby
expect(I18n.t("user_mailer.welcome.subject")).not_to include("translation missing")
```

---

## 10. Spec File Structure

One `describe` block per mailer action. Mirror the mailer class.

```ruby
# spec/mailers/user_mailer_spec.rb
RSpec.describe UserMailer, type: :mailer do
  fixtures :accounts, :users
  before { ActionMailer::Base.deliveries.clear }

  describe "#welcome" do
    let(:user) { users(:alice) }
    let(:mail) { described_class.welcome(user) }

    it "sends to the user's email" do; end
    it "has the correct subject" do; end
    it "greets the user by name" do; end
  end

  describe "#reset_password" do
    let(:user) { users(:alice) }
    let(:mail) { described_class.reset_password(user) }

    it "sends to the user's email" do; end
    it "includes the reset link" do; end
  end
end
```

---

## Quality Checklist

- [ ] `type: :mailer` set on top-level `describe`
- [ ] `ActionMailer::Base.deliveries` cleared in `before` block
- [ ] `default_url_options` configured in test environment
- [ ] Headers tested: `to`, `from`, `subject` at minimum
- [ ] Body assertions use `include`, not exact HTML
- [ ] Multipart emails test both parts via `mail.parts`
- [ ] Async delivery tested with `have_enqueued_mail`
- [ ] Guard clauses tested with `NullMail` check
- [ ] No email delivery assertions in system specs
- [ ] Fixtures used for test data
- [ ] Each `it` block tests one logical outcome
