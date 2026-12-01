import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["part", "preview"]

  refresh() {
    const parts = this.partTargets.map((select) => select.value)
    this.previewTarget.textContent = parts.every(Boolean) ? parts.join(" + ") : "Выберите три части псевдонима."
  }
}
