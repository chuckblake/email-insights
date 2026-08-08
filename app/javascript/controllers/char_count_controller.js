import { Controller } from "@hotwired/stimulus"

// Character count controller for text inputs
//
// Usage:
//   <span data-controller="char-count" data-char-count-max-value="280">
//     <span data-char-count-target="count">0</span>/280
//   </span>
//   <textarea data-char-count-target="input" data-action="input->char-count#update">
//   </textarea>
//
export default class extends Controller {
  static targets = ["input", "count"]
  static values = { max: Number }

  connect() {
    this.update()
  }

  update() {
    if (!this.hasInputTarget || !this.hasCountTarget) return

    const count = this.inputTarget.value.length
    this.countTarget.textContent = count

    if (this.hasMaxValue && count > this.maxValue) {
      this.countTarget.classList.add("text-red-500")
      this.countTarget.classList.remove("text-gray-400")
    } else {
      this.countTarget.classList.remove("text-red-500")
      this.countTarget.classList.add("text-gray-400")
    }
  }
}
