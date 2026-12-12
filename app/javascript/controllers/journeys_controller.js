import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["issue", "empty", "event", "tab", "noEvents"]

  search({ target }) {
    const term = target.value.toLowerCase().trim()
    this.issueTargets.forEach(issue => {
      issue.hidden = !issue.dataset.brand.toLowerCase().includes(term)
    })
    this.emptyTarget.hidden = this.issueTargets.some(issue => !issue.hidden)
  }

  filter({ currentTarget }) {
    const profile = currentTarget.dataset.profile
    this.tabTargets.forEach(tab => tab.setAttribute("aria-pressed", tab === currentTarget))
    this.eventTargets.forEach(event => {
      event.hidden = profile !== "all" && event.dataset.profile !== profile
    })
    this.noEventsTarget.hidden = this.eventTargets.some(event => !event.hidden)
  }

  locate({ currentTarget }) {
    this.filter({ currentTarget: this.tabTargets[0] })
    requestAnimationFrame(() => document.getElementById(currentTarget.hash.slice(1))?.scrollIntoView())
  }

  open({ currentTarget }) {
    const dialog = currentTarget.closest(".entry").querySelector("dialog")
    const image = dialog.querySelector("img[data-src]")
    if (image) image.src = image.dataset.src
    dialog.showModal()
  }
}
