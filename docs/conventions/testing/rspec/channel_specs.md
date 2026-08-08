---
title: Channel Specs
description: Testing Action Cable channels with stub_connection, stream verification, and broadcast assertions
category: convention
applies_to: [rspec, testing, action-cable, channels]
last_updated: 2026-03-16
---


# Channel Specs

Channel specs test Action Cable without real WebSocket connections. They use Rails' test adapter.

---

## 1. Always Call stub_connection

Every channel spec must call `stub_connection` with connection identifiers. Without it, `current_user` is nil and every test is meaningless.

**Good:**
```ruby
RSpec.describe ChatChannel, type: :channel do
  let(:user) { users(:alice) }
  before { stub_connection current_user: user }

  it "subscribes to room stream" do
    subscribe room_id: 42
    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from("chat_42")
  end
end
```

**Bad:**
```ruby
# No stub_connection -- current_user is nil
subscribe room_id: 42
expect(subscription).to be_confirmed  # proves nothing about auth
```

---

## 2. Always Test Connection Auth (Both Paths)

Test `ApplicationCable::Connection` separately with valid and invalid credentials.

```ruby
RSpec.describe ApplicationCable::Connection, type: :channel do
  it "connects with a valid session cookie" do
    cookies.signed[:session_token] = users(:alice).session_token
    connect "/cable"
    expect(connection.current_user).to eq(users(:alice))
  end

  it "rejects connection without auth" do
    expect { connect "/cable" }.to have_rejected_connection
  end
end
```

---

## 3. Always Test Three Subscription Outcomes

For every channel: confirmed, streams correctly, and rejected when unauthorized.

```ruby
describe "#subscribed" do
  it "streams from the user's notification channel" do
    subscribe
    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_for(user)
  end
end

# In a different spec with unauthorized user:
it "rejects when user lacks access" do
  subscribe project_id: projects(:secret).id
  expect(subscription).to be_rejected
end
```

---

## 4. Always Verify Broadcast Content

Use `have_broadcasted_to` with `a_hash_including` -- never assert on exact payloads (timestamps and IDs change).

**Good:**
```ruby
it "broadcasts message to the room" do
  subscribe room_id: 42
  expect {
    perform :speak, message: "Hello!"
  }.to have_broadcasted_to("chat_42")
    .with(a_hash_including(text: "Hello!"))
end
```

**Bad:**
```ruby
perform :speak, message: "Hello!"
# No assertion on what was broadcast or where
```

### Broadcast matcher patterns

```ruby
# Content shape
expect { perform :update_status, status: "online" }
  .to have_broadcasted_to("presence_room_42")
  .with(a_hash_including(user_id: user.id, status: "online"))

# Count
expect { perform :typing }
  .to have_broadcasted_to("chat_42").exactly(:once)

# No broadcast on invalid input
expect { perform :speak, message: "" }
  .not_to have_broadcasted_to("chat_42")
```

---

## 5. Verify Transmissions with transmissions

When a channel sends data directly to the subscriber (not a broadcast):

```ruby
it "transmits recent messages to the subscriber" do
  subscribe room_id: 42
  perform :request_history
  expect(transmissions.last).to include("type" => "history")
  expect(transmissions.last["messages"].length).to eq(10)
end
```

---

## 6. Always Subscribe Fresh in Every Example

Never rely on subscription state from a previous test.

**Good:**
```ruby
it "broadcasts message" do
  subscribe room_id: 42
  expect { perform :speak, message: "Hello!" }.to have_broadcasted_to("chat_42")
end

it "rejects empty messages" do
  subscribe room_id: 42
  expect { perform :speak, message: "" }.not_to have_broadcasted_to("chat_42")
end
```

**Bad:**
```ruby
it "then broadcasts another" do
  perform :speak, message: "First"  # depends on previous test's subscribe
  expect { perform :speak, message: "Second" }
    .to have_broadcasted_to("chat_42").exactly(:twice)
end
```

---

## 7. Never Open Real WebSocket Connections

Never use `WebSocket::Client`, `sleep`, or JavaScript clients in channel specs.

---

## 8. Test Presence Join/Leave Events

Test join and leave as regular channel actions. Verify broadcast content includes event type and user identity.

```ruby
describe "#subscribed" do
  it "broadcasts a join event" do
    expect { subscribe room_id: 42 }
      .to have_broadcasted_to("presence_room_42")
      .with(a_hash_including(event: "join", user_id: user.id))
  end
end

describe "#unsubscribed" do
  it "broadcasts a leave event" do
    subscribe room_id: 42
    expect { subscription.unsubscribe_from_channel }
      .to have_broadcasted_to("presence_room_42")
      .with(a_hash_including(event: "leave", user_id: user.id))
  end
end
```

---

## 9. Test Rate Limiting (Both Sides)

```ruby
it "throttles after exceeding rate limit" do
  subscribe room_id: 42
  5.times { perform :speak, message: "ok" }
  expect { perform :speak, message: "one too many" }
    .not_to have_broadcasted_to("chat_42")
  expect(transmissions.last).to include("error" => "Rate limit exceeded")
end
```

---

## 10. Test Controller-Triggered Broadcasts in Request Specs

When a controller action triggers a broadcast (e.g., via model callback), test it in the request spec, not the channel spec.

**Good -- in `spec/requests/messages_spec.rb`:**
```ruby
it "broadcasts the new message to the room channel" do
  expect {
    post room_messages_path(rooms(:general)), params: { message: { body: "Hello" } }
  }.to have_broadcasted_to("chat_#{rooms(:general).id}")
    .with(a_hash_including(body: "Hello"))
end
```

**Bad -- in channel spec:**
```ruby
Message.create!(room_id: 42, body: "Hello", user: user)  # bypasses controller
```

---

## Quality Checklist

- [ ] Every channel spec calls `stub_connection` with identifiers
- [ ] Connection spec tests both valid auth and rejection
- [ ] Subscriptions tested for: confirmed, correct stream, rejected
- [ ] Broadcasts verified with `a_hash_including`, not exact payloads
- [ ] Each example subscribes independently
- [ ] No real WebSocket connections, no `sleep`
- [ ] Actions use `have_broadcasted_to` block syntax
- [ ] Transmissions verified with `transmissions`
- [ ] Controller-triggered broadcasts tested in request specs
- [ ] Presence join/leave assert on broadcast content
- [ ] Rate limiting tests both allowed and throttled cases
