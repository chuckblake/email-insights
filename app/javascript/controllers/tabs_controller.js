import { Controller } from "@hotwired/stimulus"

// Tabs controller for switching between content panels
// Usage:
//   <div data-controller="tabs" data-tabs-active-class="admin-button--primary"
//        data-tabs-inactive-class="admin-button--secondary">
//     <button data-tabs-target="tab" data-action="tabs#switch" data-tabs-index-param="0">Tab 1</button>
//     <button data-tabs-target="tab" data-action="tabs#switch" data-tabs-index-param="1">Tab 2</button>
//     <div data-tabs-target="panel">Panel 1 content</div>
//     <div data-tabs-target="panel" class="hidden">Panel 2 content</div>
//   </div>
//
export default class extends Controller {
  static targets = ["tab", "panel"]
  static classes = ["active", "inactive"]
  static values = { index: { type: Number, default: 0 } }

  connect() {
    this.showTab(this.indexValue)
  }

  switch(event) {
    event.preventDefault()
    const index = event.params.index
    this.showTab(index)
  }

  showTab(index) {
    this.panelTargets.forEach((panel, i) => {
      panel.classList.toggle("hidden", i !== index)
    })

    this.tabTargets.forEach((tab, i) => {
      if (i === index) {
        tab.classList.remove(this.inactiveClass || "admin-button--secondary")
        tab.classList.add(this.activeClass || "admin-button--primary")
      } else {
        tab.classList.remove(this.activeClass || "admin-button--primary")
        tab.classList.add(this.inactiveClass || "admin-button--secondary")
      }
    })

    this.indexValue = index
  }
}
