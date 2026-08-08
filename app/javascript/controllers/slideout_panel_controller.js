import { Controller } from "@hotwired/stimulus"

// Handles slideout panel for forms, detail views, and bulk operations.
// Opens panel, loads content via Turbo Frame, closes on success/overlay/Esc.
//
// Simple open (inline link with turbo-frame targeting):
//   <a href="/new" data-turbo-frame="slideout_panel_frame"
//      data-action="click->slideout-panel#show">New Item</a>
//
// Open with src (controller sets frame src):
//   <button data-action="click->slideout-panel#openWithSrc"
//           data-slideout-panel-src-param="/records/1">View Record</button>
//
// Form auto-close on success:
//   <form data-action="turbo:submit-end->slideout-panel#closeOnSuccess">
//
export default class extends Controller {
  static targets = ["panel", "overlay", "frame", "actionSelect"]
  static values = {
    url: String,
    idParam: { type: String, default: "ids" },
    bulkActionUrl: { type: String, default: "" }
  }

  connect() {
    // Panel starts hidden (translated off-screen)
    this.panelTarget.classList.add("translate-x-full")
  }

  // Called when action dropdown changes (bulk operations)
  open(event) {
    const action = event.target.value
    if (!action) return

    // Immediate actions that don't need a panel - submit form directly
    const immediateActions = ["delete"]
    if (immediateActions.includes(action)) {
      this.submitImmediateAction(action)
      event.target.value = ""
      return
    }

    // Collect selected IDs from checkboxes
    const checkboxes = document.querySelectorAll('[data-bulk-selection-target="checkbox"]:checked')
    const ids = Array.from(checkboxes).map(cb => cb.value)

    if (ids.length === 0) {
      alert("Please select at least one item")
      event.target.value = ""
      return
    }

    // Build URL with params (use configurable param name)
    const url = new URL(this.urlValue, window.location.origin)
    url.searchParams.set("operation_type", action)
    const paramName = `${this.idParamValue}[]`
    ids.forEach(id => url.searchParams.append(paramName, id))

    // Load content via Turbo Frame
    this.loadFrame(url.toString())

    // Show panel with animation
    this.show()

    // Reset dropdown
    event.target.value = ""
  }

  // Open panel and load content from a URL via Stimulus params
  openWithSrc(event) {
    event?.preventDefault()

    const src = event?.params?.src
    if (src) this.loadFrame(src)

    this.show()
  }

  show() {
    // Show overlay
    this.overlayTarget.classList.remove("hidden")

    // Trigger animation on next frame
    requestAnimationFrame(() => {
      this.overlayTarget.classList.remove("opacity-0")
      this.panelTarget.classList.remove("translate-x-full")
    })

    // Prevent body scroll
    document.body.classList.add("overflow-hidden")
  }

  // Simple open for link clicks - just shows panel, Turbo Frame handles content loading
  openPanel(event) {
    // Let the link work normally (Turbo Frame will load content)
    // Just show the panel
    this.show()
  }

  close() {
    // Animate out
    this.panelTarget.classList.add("translate-x-full")
    this.overlayTarget.classList.add("opacity-0")

    // Hide overlay after animation
    setTimeout(() => {
      this.overlayTarget.classList.add("hidden")
      document.body.classList.remove("overflow-hidden")
      this.resetFrame()
    }, 300)
  }

  // Close panel when a form submission succeeds (turbo:submit-end with 2xx)
  closeOnSuccess(event) {
    if (event.detail.success) {
      this.close()
    }
  }

  // Close on escape key
  closeOnEscape(event) {
    if (event.key === "Escape") {
      this.close()
    }
  }

  // Load content into the Turbo Frame
  loadFrame(src) {
    if (this.hasFrameTarget) {
      this.frameTarget.removeAttribute("complete")
      this.frameTarget.src = src
    }
  }

  // Reset the frame to its initial state so the next open gets fresh content
  resetFrame() {
    if (this.hasFrameTarget && this.frameTarget.hasAttribute("src")) {
      this.frameTarget.removeAttribute("complete")
      this.frameTarget.removeAttribute("src")
      this.frameTarget.innerHTML = this.frameTarget.dataset.placeholder || ""
    }
  }

  // Submit an immediate action without opening the panel
  submitImmediateAction(action) {
    const checkboxes = document.querySelectorAll('[data-bulk-selection-target="checkbox"]:checked')
    const ids = Array.from(checkboxes).map(cb => cb.value)

    if (ids.length === 0) {
      alert("Please select at least one item")
      return
    }

    // Confirm delete action
    if (action === "delete") {
      const confirmed = confirm(`Are you sure you want to delete ${ids.length} item(s)? This action cannot be undone.`)
      if (!confirmed) return
    }

    // Build and submit a form
    const form = document.createElement("form")
    form.method = "POST"
    form.action = this.bulkActionUrlValue

    // Add CSRF token
    const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content
    if (csrfToken) {
      const csrfInput = document.createElement("input")
      csrfInput.type = "hidden"
      csrfInput.name = "authenticity_token"
      csrfInput.value = csrfToken
      form.appendChild(csrfInput)
    }

    // Add action
    const actionInput = document.createElement("input")
    actionInput.type = "hidden"
    actionInput.name = "bulk_action"
    actionInput.value = action
    form.appendChild(actionInput)

    // Add selected IDs (use configurable param name)
    ids.forEach(id => {
      const idInput = document.createElement("input")
      idInput.type = "hidden"
      idInput.name = `${this.idParamValue}[]`
      idInput.value = id
      form.appendChild(idInput)
    })

    document.body.appendChild(form)
    form.submit()
  }
}
