import { Controller } from "@hotwired/stimulus"

// Form-reset controller - clears form fields after successful turbo submit
// Usage:
//   <%= form_with data: { controller: "form-reset", action: "turbo:submit-end->form-reset#reset" } %>
//     <%= f.text_area :message, data: { form_reset_target: "field" } %>
//   <% end %>
//
export default class extends Controller {
  static targets = ["field"]

  reset() {
    this.fieldTargets.forEach(field => {
      field.value = ""
    })
  }
}
