import { Controller } from "@hotwired/stimulus"

// Generic textarea behaviors: submit-on-enter, auto-resize, post-submit reset.
// Wire on any form with a textarea:
//
//   <form data-controller="textarea"
//         data-action="turbo:submit-end->textarea#reset">
//     <textarea data-textarea-target="input"
//               data-action="keydown.enter->textarea#submitOnEnter input->textarea#resize">
//     </textarea>
//   </form>
//
// Configurable max height (default 150px):
//   data-textarea-max-height-value="200"
//
export default class extends Controller {
  static targets = ["input"]
  static values = { maxHeight: { type: Number, default: 150 } }

  submitOnEnter(event) {
    if (event.shiftKey) return
    event.preventDefault()
    if (this.inputTarget.value.trim()) {
      this.element.requestSubmit()
    }
  }

  resize() {
    this.inputTarget.style.height = "auto"
    this.inputTarget.style.height = Math.min(this.inputTarget.scrollHeight, this.maxHeightValue) + "px"
  }

  reset() {
    this.inputTarget.value = ""
    this.resize()
  }
}
