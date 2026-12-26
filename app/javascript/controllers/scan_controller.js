import { Controller } from "@hotwired/stimulus"

// Sends the photo as soon as it's taken, and says so if there's no connection.
export default class extends Controller {
  static targets = [ "offline" ]

  submit(event) {
    if (event.target.files.length > 0) event.target.form.requestSubmit()
  }

  hideOffline() {
    this.offlineTarget.hidden = true
  }

  showOffline() {
    this.offlineTarget.hidden = false
    this.element.querySelector("form").reset() // so the same photo can be chosen again
  }
}
