import { Controller } from "@hotwired/stimulus"

// Handles bulk selection of items in lists
export default class extends Controller {
  static targets = ["selectAll", "checkbox", "actions", "actionsBar", "count", "actionSelect", "submitButton"]

  connect() {
    this.updateUI()
  }

  toggleAll(event) {
    const checked = event ? event.target.checked : false
    this.checkboxTargets.forEach(cb => cb.checked = checked)
    this.updateUI()
  }

  toggle() {
    this.updateUI()
  }

  selectAll(event) {
    if (event) event.preventDefault()
    this.checkboxTargets.forEach(cb => cb.checked = true)
    this.updateUI()
  }

  selectNone(event) {
    if (event) event.preventDefault()
    this.checkboxTargets.forEach(cb => cb.checked = false)
    this.updateUI()
  }

  // Handle action select change
  actionChanged() {
    this.updateUI()
  }

  get selectedIds() {
    return this.checkboxTargets
      .filter(cb => cb.checked)
      .map(cb => cb.value)
  }

  updateUI() {
    const count = this.selectedIds.length

    // Show/hide actions (legacy target)
    if (this.hasActionsTarget) {
      this.actionsTarget.classList.toggle("hidden", count === 0)
    }

    // Show/hide actions bar
    if (this.hasActionsBarTarget) {
      this.actionsBarTarget.style.display = count > 0 ? "flex" : "none"
    }

    // Update count display
    if (this.hasCountTarget) {
      this.countTarget.textContent = count
    }

    // Enable/disable submit button
    if (this.hasSubmitButtonTarget) {
      if (this.hasActionSelectTarget) {
        this.submitButtonTarget.disabled = count === 0 || !this.actionSelectTarget.value
      } else {
        this.submitButtonTarget.disabled = count === 0
      }
    }

    // Update select all checkbox state
    if (this.hasSelectAllTarget) {
      const allChecked = this.checkboxTargets.length > 0 &&
                        this.checkboxTargets.length === count
      this.selectAllTarget.checked = allChecked
      this.selectAllTarget.indeterminate = count > 0 && !allChecked
    }
  }
}
