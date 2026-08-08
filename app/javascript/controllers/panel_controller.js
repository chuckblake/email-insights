import { Controller } from "@hotwired/stimulus"

// Generic persistent floating panel controller.
// All behavior configured via HTML data attributes.
//
// Usage:
//   <div data-controller="panel"
//        data-panel-storage-key-value="debug_panel"
//        data-panel-param-key-value="debug"
//        data-panel-start-hidden-value="true">
//     <button data-panel-target="trigger" data-action="panel#toggle" class="hidden">...</button>
//     <div data-panel-target="panel" class="hidden opacity-0 scale-95 transition-all duration-150 ease-out">
//       ...content...
//     </div>
//   </div>
//
export default class extends Controller {
  static targets = ["trigger", "panel", "frame"]
  static values = {
    storageKey: String,
    paramKey: String,
    startHidden: { type: Boolean, default: true }
  }

  connect() {
    this.handleEscape = this.handleEscape.bind(this)
    document.addEventListener("keydown", this.handleEscape)

    // Check URL param for activation
    if (new URLSearchParams(window.location.search).get(this.paramKeyValue) === "true") {
      localStorage.setItem(this.storageKeyValue, "true")
    }

    // If startHidden and not activated, stay fully hidden
    if (this.startHiddenValue && localStorage.getItem(this.storageKeyValue) !== "true") {
      return
    }

    // Show trigger
    this.triggerTarget.classList.remove("hidden")

    // Restore panel open state
    if (localStorage.getItem(`${this.storageKeyValue}_open`) === "true") {
      this.show()
    }
  }

  disconnect() {
    document.removeEventListener("keydown", this.handleEscape)
  }

  toggle(event) {
    event?.preventDefault()
    if (this.panelTarget.classList.contains("hidden")) {
      this.show()
    } else {
      this.hide()
    }
  }

  close(event) {
    event?.preventDefault()
    this.hide()
    localStorage.removeItem(`${this.storageKeyValue}_open`)
  }

  activate() {
    localStorage.setItem(this.storageKeyValue, "true")
    this.triggerTarget.classList.remove("hidden")
    this.show()
  }

  turnOff(event) {
    event?.preventDefault()
    localStorage.removeItem(this.storageKeyValue)
    localStorage.removeItem(`${this.storageKeyValue}_open`)
    this.triggerTarget.classList.add("hidden")
    this.panelTarget.classList.add("hidden")
  }

  // --- Private ---

  show() {
    this.panelTarget.classList.remove("hidden")
    localStorage.setItem(`${this.storageKeyValue}_open`, "true")

    // Lazy-load Turbo Frame if present and no src yet
    if (this.hasFrameTarget && !this.frameTarget.src && this.frameTarget.dataset.src) {
      this.frameTarget.src = this.frameTarget.dataset.src
    }

    // Animate in on next frame
    requestAnimationFrame(() => {
      this.panelTarget.classList.add("opacity-100", "scale-100")
      this.panelTarget.classList.remove("opacity-0", "scale-95")
    })
  }

  hide() {
    this.panelTarget.classList.remove("opacity-100", "scale-100")
    this.panelTarget.classList.add("opacity-0", "scale-95")
    localStorage.setItem(`${this.storageKeyValue}_open`, "false")

    setTimeout(() => {
      this.panelTarget.classList.add("hidden")
    }, 150)
  }

  handleEscape(event) {
    if (event.key === "Escape" && !this.panelTarget.classList.contains("hidden")) {
      this.close()
    }
  }
}
