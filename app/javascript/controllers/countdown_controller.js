import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Counts down the time left on a hold. The server decides when it really ends;
// this only shows the time and reloads the page when it reaches zero.
export default class extends Controller {
  static targets = [ "clock" ]
  static values = { seconds: Number }

  connect() {
    this.endsAt = Date.now() + this.secondsValue * 1000
    this.timer = setInterval(() => this.tick(), 250)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  tick() {
    const left = Math.max(0, Math.ceil((this.endsAt - Date.now()) / 1000))
    this.clockTarget.textContent = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, "0")}`

    if (left === 0) {
      this.disconnect()
      Turbo.visit(window.location.href, { action: "replace" })
    }
  }
}
