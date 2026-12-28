import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Reloads the current page every second while its tab is visible.
export default class extends Controller {
  connect() {
    this.timer = setInterval(() => {
      if (!document.hidden) Turbo.visit(window.location.href, { action: "replace" })
    }, 1000)
  }

  disconnect() {
    clearInterval(this.timer)
  }
}
