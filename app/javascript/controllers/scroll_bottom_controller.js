import { Controller } from "@hotwired/stimulus"

// Scroll-bottom controller - auto-scrolls to bottom on connect and DOM changes
// Usage:
//   <div data-controller="scroll-bottom">
//     <!-- content that updates -->
//   </div>
//
export default class extends Controller {
  connect() {
    this.scrollToBottom()
    this.observe()
  }

  disconnect() {
    if (this.observer) {
      this.observer.disconnect()
    }
  }

  scrollToBottom() {
    this.element.scrollTop = this.element.scrollHeight
  }

  observe() {
    this.observer = new MutationObserver(() => this.scrollToBottom())
    this.observer.observe(this.element, { childList: true, subtree: true })
  }
}
