import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.timer = window.setInterval(() => {
      if (document.visibilityState === "visible" && this.element.getAttribute("aria-busy") !== "true") {
        this.element.reload()
      }
    }, 15000)
  }

  disconnect() {
    window.clearInterval(this.timer)
  }
}
