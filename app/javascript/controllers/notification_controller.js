import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    delay: { type: Number, default: 5000 }
  }

  connect() {
    this.show()
    if (this.delayValue > 0) {
      this.timeout = setTimeout(() => this.hide(), this.delayValue)
    }
  }

  disconnect() {
    if (this.timeout) {
      clearTimeout(this.timeout)
    }
  }

  show() {
    this.element.classList.remove("opacity-0", "translate-x-6")
    this.element.classList.add("opacity-100", "translate-x-0")
  }

  hide() {
    this.element.classList.remove("opacity-100", "translate-x-0")
    this.element.classList.add("opacity-0", "translate-x-6")

    setTimeout(() => {
      this.element.remove()
    }, 300)
  }
}
