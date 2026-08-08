import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["sidebar", "branding", "label"]
  static values = {
    collapsed: { type: Boolean, default: false },
    expandedClass: { type: String, default: "admin-sidebar--expanded" },
    collapsedClass: { type: String, default: "admin-sidebar--collapsed" },
    storageKey: { type: String, default: "sidebar-collapsed" }
  }

  connect() {
    // Restore state from localStorage
    const stored = localStorage.getItem(this.storageKeyValue)
    if (stored !== null) {
      this.collapsedValue = stored === "true"
    }
    this.updateState()
  }

  toggle() {
    this.collapsedValue = !this.collapsedValue
    localStorage.setItem(this.storageKeyValue, this.collapsedValue)
    this.updateState()
  }

  updateState() {
    if (this.collapsedValue) {
      this.sidebarTarget.classList.add(this.collapsedClassValue)
      this.sidebarTarget.classList.remove(this.expandedClassValue)
    } else {
      this.sidebarTarget.classList.remove(this.collapsedClassValue)
      this.sidebarTarget.classList.add(this.expandedClassValue)
    }
  }
}
