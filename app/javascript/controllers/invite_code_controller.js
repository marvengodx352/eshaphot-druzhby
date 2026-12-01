import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["field", "details", "pending"]

  connect() {
    const code = window.location.hash.slice(1)
    if (!/^[A-Za-z0-9_-]{43}$/.test(code)) return

    this.fieldTarget.value = code
    if (this.hasDetailsTarget) this.detailsTarget.open = true
    if (this.hasPendingTarget) this.pendingTarget.hidden = true
    const { pathname, search } = window.location
    window.history.replaceState(window.history.state, "", pathname + search)
  }
}
