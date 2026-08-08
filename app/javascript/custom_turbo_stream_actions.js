// Custom Turbo Stream Actions
// Import this file in application.js to register custom actions

// =============================================================================
// ANALYTICS ACTIONS
// =============================================================================

// Track an analytics event
// Usage: turbo_stream_action_tag(:analytics_track, event: "event_name", properties: { key: "value" }.to_json)
Turbo.StreamActions.analytics_track = function () {
  const event = this.getAttribute("event")
  const properties = JSON.parse(this.getAttribute("properties") || "{}")
  if (window.posthog) {
    window.posthog.capture(event, properties)
  }
}

// Identify a user in analytics
// Usage: turbo_stream_action_tag(:analytics_identify, distinct_id: user.id, properties: { email: user.email }.to_json)
Turbo.StreamActions.analytics_identify = function () {
  const distinctId = this.getAttribute("distinct_id")
  const properties = JSON.parse(this.getAttribute("properties") || "{}")
  if (window.posthog) {
    window.posthog.identify(distinctId, properties)
  }
}

// Reset analytics session (logout)
// Usage: turbo_stream_action_tag(:analytics_reset)
Turbo.StreamActions.analytics_reset = function () {
  if (window.posthog) {
    window.posthog.reset()
  }
}

// =============================================================================
// NAVIGATION ACTIONS
// =============================================================================

// Redirect to a URL (full page load to ensure clean JS state)
// Usage: turbo_stream_action_tag(:redirect_to, url: "/some/path")
Turbo.StreamActions.redirect_to = function () {
  const url = this.getAttribute("url")
  if (url) window.location.href = url
}

// Log a message to the browser console
// Usage: turbo_stream_action_tag(:console_log, message: "debug info")
Turbo.StreamActions.console_log = function () {
  const message = this.getAttribute("message")
  const level = this.getAttribute("level") || "log"

  let output
  try {
    output = JSON.parse(message)
  } catch {
    output = message
  }

  const validLevels = ["log", "info", "warn", "error", "debug"]
  const logLevel = validLevels.includes(level) ? level : "log"
  console[logLevel]("[TurboStream]", output)
}
