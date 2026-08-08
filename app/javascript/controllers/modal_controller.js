import { Controller } from "@hotwired/stimulus"

// Modal controller for showing/hiding modal dialogs.
// Supports inline content and lazy-loaded backend content via Turbo Frames.
//
// Inline content:
//   <div data-controller="modal">
//     <button data-action="modal#open">Open Modal</button>
//     <div data-modal-target="dialog" class="hidden">
//       <div data-modal-target="backdrop" data-action="click->modal#close"></div>
//       <div data-modal-target="panel">Modal content</div>
//     </div>
//   </div>
//
// Backend-loaded content:
//   <div data-controller="modal">
//     <button data-action="modal#open" data-modal-src-param="/records/1">View Record</button>
//     <div data-modal-target="dialog" class="hidden">
//       <div data-modal-target="backdrop" data-action="click->modal#close"></div>
//       <div data-modal-target="panel" class="modal-panel modal-panel--md">
//         <turbo-frame id="modal_content">
//           <div class="animate-pulse p-6">Loading...</div>
//         </turbo-frame>
//       </div>
//     </div>
//   </div>
//
export default class extends Controller {
  static targets = ["dialog", "backdrop", "panel"]
  static values = {
    autoOpen: { type: Boolean, default: false },
    removeOnClose: { type: Boolean, default: false }
  }

  connect() {
    this.handleEscape = this.handleEscape.bind(this)
    document.addEventListener("keydown", this.handleEscape)

    if (this.autoOpenValue) {
      requestAnimationFrame(() => this.open())
    }

    // Auto-close modal on successful form submission
    this.handleFormSubmit = this.handleFormSubmit.bind(this)
    this.element.addEventListener("turbo:submit-end", this.handleFormSubmit)
  }

  disconnect() {
    document.removeEventListener("keydown", this.handleEscape)
    this.element.removeEventListener("turbo:submit-end", this.handleFormSubmit)
    document.body.classList.remove("overflow-hidden")
  }

  handleFormSubmit(event) {
    if (event.detail.success) {
      this.hide()
    }
  }

  open(event) {
    event?.preventDefault()

    // Load frame content if src provided via Stimulus params
    const src = event?.params?.src
    if (src) this.loadFrame(src)

    this.show()
  }

  close(event) {
    event?.preventDefault()
    this.hide()
  }

  backdropClick(event) {
    if (this.hasBackdropTarget && event.target === this.backdropTarget) {
      this.hide()
    }
  }

  handleEscape(event) {
    if (event.key === "Escape" && this.hasDialogTarget && !this.dialogTarget.classList.contains("hidden")) {
      this.hide()
    }
  }

  show() {
    if (this.hasDialogTarget) {
      this.dialogTarget.classList.remove("hidden")
      document.body.classList.add("overflow-hidden")

      // Animate in
      requestAnimationFrame(() => {
        if (this.hasBackdropTarget) {
          this.backdropTarget.classList.add("opacity-100")
          this.backdropTarget.classList.remove("opacity-0")
        }
        if (this.hasPanelTarget) {
          this.panelTarget.classList.add("opacity-100", "scale-100")
          this.panelTarget.classList.remove("opacity-0", "scale-95")
        }
      })
    }
  }

  hide() {
    if (this.hasDialogTarget) {
      // Animate out
      if (this.hasBackdropTarget) {
        this.backdropTarget.classList.remove("opacity-100")
        this.backdropTarget.classList.add("opacity-0")
      }
      if (this.hasPanelTarget) {
        this.panelTarget.classList.remove("opacity-100", "scale-100")
        this.panelTarget.classList.add("opacity-0", "scale-95")
      }

      // Hide or remove after animation
      setTimeout(() => {
        if (this.removeOnCloseValue) {
          this.element.remove()
        } else if (this.hasDialogTarget) {
          this.dialogTarget.classList.add("hidden")
        }
        document.body.classList.remove("overflow-hidden")
        this.resetFrame()
      }, 150)
    }
  }

  // Load content into the Turbo Frame inside the panel
  loadFrame(src) {
    if (!this.hasPanelTarget) return

    const frame = this.panelTarget.querySelector("turbo-frame")
    if (frame) {
      frame.removeAttribute("complete")
      frame.src = src
    }
  }

  // Reset the frame to its placeholder state so the next open gets fresh content
  resetFrame() {
    if (!this.hasPanelTarget) return

    const frame = this.panelTarget.querySelector("turbo-frame")
    if (frame && frame.hasAttribute("src")) {
      frame.removeAttribute("complete")
      frame.removeAttribute("src")
      // Restore placeholder if available
      const placeholder = frame.dataset.placeholder
      if (placeholder) {
        frame.innerHTML = placeholder
      }
    }
  }
}
