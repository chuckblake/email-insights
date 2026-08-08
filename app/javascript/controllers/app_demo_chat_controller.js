import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="app-demo-chat"
export default class extends Controller {
  static targets = ["container", "messages", "message"]

  connect() {
    this.reorderMessages()
    this.scrollToBottom()

    // Watch for new messages or chunks being appended
    this.observer = new MutationObserver((mutations) => {
      const hasNewMessages = mutations.some(m =>
        m.type === "childList" && m.addedNodes.length > 0
      )

      if (hasNewMessages) {
        this.reorderMessages()
      }

      this.scrollToBottom()
    })

    this.observer.observe(this.messagesTarget, {
      childList: true,
      subtree: true,
      characterData: true
    })
  }

  disconnect() {
    if (this.observer) {
      this.observer.disconnect()
    }
  }

  reorderMessages() {
    const container = this.messagesTarget
    const messages = Array.from(container.querySelectorAll("[data-created-at]"))

    if (messages.length < 2) return

    const sorted = messages.slice().sort((a, b) => {
      const aTime = a.getAttribute("data-created-at")
      const bTime = b.getAttribute("data-created-at")
      return aTime.localeCompare(bTime)
    })

    // Only reorder if needed
    const needsReorder = sorted.some((el, i) => el !== messages[i])
    if (!needsReorder) return

    sorted.forEach(el => container.appendChild(el))
  }

  scrollToBottom() {
    requestAnimationFrame(() => {
      this.containerTarget.scrollTop = this.containerTarget.scrollHeight
    })
  }
}
