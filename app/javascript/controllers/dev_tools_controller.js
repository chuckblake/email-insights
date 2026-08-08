import { Controller } from "@hotwired/stimulus"

// Activates all panel controllers on the page from the admin header.
// Scoped to the body so the header button can use data-action.
export default class extends Controller {
  static outlets = ["panel"]

  activateAll() {
    this.panelOutlets.forEach(panel => panel.activate())
  }
}
