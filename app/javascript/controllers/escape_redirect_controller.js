import { Controller } from "@hotwired/stimulus"

// Redirects to a URL when ESC key is pressed
export default class extends Controller {
  static values = { url: String }

  connect() {
    this.handleKeydown = this.handleKeydown.bind(this)
    document.addEventListener("keydown", this.handleKeydown)
  }

  disconnect() {
    document.removeEventListener("keydown", this.handleKeydown)
  }

  handleKeydown(event) {
    if (event.key === "Escape" && this.hasUrlValue) {
      window.location.href = this.urlValue
    }
  }
}
