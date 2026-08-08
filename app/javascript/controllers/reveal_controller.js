import { Controller } from "@hotwired/stimulus"

// Toggles visibility of content targets. Supports two modes:
//
// 1. Simple toggle (checkboxes, buttons):
//    <div data-controller="reveal">
//      <input type="checkbox" data-action="change->reveal#toggle">
//      <div data-reveal-target="content" class="hidden">Toggled content</div>
//    </div>
//
// 2. Value-based match (radios, selects, links, buttons):
//    <div data-controller="reveal" data-reveal-default-value="a">
//      <input type="radio" value="a" data-action="change->reveal#match">
//      <input type="radio" value="b" data-action="change->reveal#match">
//      <div data-reveal-target="content" data-reveal-match-value="a">Shown when A</div>
//      <div data-reveal-target="content" data-reveal-match-value="b">Shown when B</div>
//    </div>
//
//    Links/buttons use Stimulus params:
//      <a href="#" data-action="click->reveal#match" data-reveal-match-param="a">Tab A</a>
//      <button data-action="click->reveal#match" data-reveal-match-param="b">Tab B</button>
//
// 3. Lazy-loaded content from backend (Turbo Frame inside content target):
//    <div data-reveal-target="content" data-reveal-match-value="details" class="hidden"
//         data-reveal-src="/records/1/details">
//      <turbo-frame id="record_details">
//        <div class="animate-pulse">Loading...</div>
//      </turbo-frame>
//    </div>
//
//    When revealed, the controller sets the frame's src to trigger loading.
//    Content is fetched once — subsequent reveals show cached content.
//    The backend renders a standard Turbo Frame response.
//
// Options:
//   data-reveal-hidden-class  - CSS class for hidden state (default: "hidden")
//   data-reveal-default-value - Initial value for match mode
//
export default class extends Controller {
  static targets = ["content"]
  static values = { default: String }

  get hiddenClass() {
    return this.data.get("hiddenClass") || "hidden"
  }

  connect() {
    if (this.hasDefaultValue) {
      this.revealByValue(this.defaultValue)
    }
  }

  toggle() {
    this.contentTargets.forEach(target => {
      target.classList.toggle(this.hiddenClass)
    })
  }

  show() {
    this.contentTargets.forEach(target => this.revealTarget(target))
  }

  hide() {
    this.contentTargets.forEach(target => {
      target.classList.add(this.hiddenClass)
    })
  }

  // Show content targets matching a value, hide all others.
  // Reads value from: Stimulus params (links/buttons), input value (radios/selects),
  // or dataset (data-value fallback).
  match(event) {
    const value = event.params.match || event.target.value || event.target.dataset.value
    if (!value) return

    // Prevent navigation for links/buttons, but not for radio/select change events
    if (event.type === "click") event.preventDefault()

    this.revealByValue(value)
  }

  // Private

  revealByValue(value) {
    if (!value) return

    this.contentTargets.forEach(target => {
      if (target.dataset.revealMatchValue === value) {
        this.revealTarget(target)
      } else if (target.dataset.revealMatchValue) {
        target.classList.add(this.hiddenClass)
      }
    })
  }

  revealTarget(target) {
    target.classList.remove(this.hiddenClass)
    this.loadFrame(target)
  }

  loadFrame(target) {
    const src = target.dataset.revealSrc
    if (!src) return

    const frame = target.querySelector("turbo-frame")
    if (frame && !frame.hasAttribute("complete")) {
      frame.src = src
    }
  }
}
