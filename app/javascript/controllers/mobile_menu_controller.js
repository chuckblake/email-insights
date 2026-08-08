import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["menu", "hamburger", "close", "overlay"]

  connect() {
    this.close()
    this.boundCloseOnEscape = this.closeOnEscape.bind(this)
  }

  disconnect() {
    document.removeEventListener("keydown", this.boundCloseOnEscape)
  }

  toggle() {
    if (this.menuTarget.classList.contains("hidden")) {
      this.open()
    } else {
      this.close()
    }
  }

  open() {
    this.menuTarget.classList.remove("hidden")
    if (this.hasOverlayTarget) {
      this.overlayTarget.classList.remove("hidden")
    }
    if (this.hasHamburgerTarget) {
      this.hamburgerTarget.classList.add("hidden")
    }
    if (this.hasCloseTarget) {
      this.closeTarget.classList.remove("hidden")
    }
    document.addEventListener("keydown", this.boundCloseOnEscape)
  }

  close() {
    this.menuTarget.classList.add("hidden")
    if (this.hasOverlayTarget) {
      this.overlayTarget.classList.add("hidden")
    }
    if (this.hasHamburgerTarget) {
      this.hamburgerTarget.classList.remove("hidden")
    }
    if (this.hasCloseTarget) {
      this.closeTarget.classList.add("hidden")
    }
    document.removeEventListener("keydown", this.boundCloseOnEscape)
  }

  closeOnEscape(event) {
    if (event.key === "Escape") {
      this.close()
    }
  }
}