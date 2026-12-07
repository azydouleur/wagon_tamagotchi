import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["alert", "message"]
  static values = { url: String }

  connect() {
    this.checking = false
    this.abortController = new AbortController()

    this.check()

    this.timer = setInterval(() => {
      this.check()
    }, 60000)
  }

  disconnect() {
    clearInterval(this.timer)
    this.abortController.abort()
  }

  async check() {
    if (this.checking) return

    this.checking = true
    const signal = this.abortController.signal

    try {
      const response = await fetch(this.urlValue, {
        headers: { Accept: "application/json" },
        cache: "no-store",
        signal
      })

      if (!response.ok || response.redirected) return

      const data = await response.json()

      if (data.notification && !signal.aborted) {
        this.messageTarget.textContent = data.notification
        this.alertTarget.classList.remove("d-none")
      }
    } catch (error) {
      if (error.name !== "AbortError") {
        console.error("Tamagotchi status check failed", error)
      }
    } finally {
      if (!signal.aborted) this.checking = false
    }
  }

  dismiss() {
    this.alertTarget.classList.add("d-none")
  }
}