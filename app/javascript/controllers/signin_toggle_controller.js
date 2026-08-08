import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["magicLink", "password"]

  showPassword(event) {
    event.preventDefault()
    const sourceEmail = this.magicLinkTarget.querySelector("input[type='email']")?.value
    this.magicLinkTarget.classList.add("hidden")
    this.passwordTarget.classList.remove("hidden")
    const emailField = this.passwordTarget.querySelector("input[type='email']")
    if (emailField) {
      if (sourceEmail) emailField.value = sourceEmail
      emailField.focus()
    }
  }

  showMagicLink(event) {
    event.preventDefault()
    const sourceEmail = this.passwordTarget.querySelector("input[type='email']")?.value
    this.passwordTarget.classList.add("hidden")
    this.magicLinkTarget.classList.remove("hidden")
    const emailField = this.magicLinkTarget.querySelector("input[type='email']")
    if (emailField) {
      if (sourceEmail) emailField.value = sourceEmail
      emailField.focus()
    }
  }
}
