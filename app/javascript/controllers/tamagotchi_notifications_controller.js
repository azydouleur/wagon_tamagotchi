import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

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
    if (this.checking || document.hidden) return

    this.checking = true
    const signal = this.abortController.signal
    const dashboard = document.querySelector(".dashboard")

    try {
      const response = await fetch(this.statusUrl(dashboard), {
        headers: { Accept: "application/json" },
        cache: "no-store",
        signal
      })

      if (!response.ok || response.redirected) return

      const data = await response.json()
      if (signal.aborted) return

      if (data.dashboard_updates && dashboard === document.querySelector(".dashboard")) {
        Turbo.renderStreamMessage(data.dashboard_updates)
      }

      if (data.notification) {
        this.notificationFeeling = data.feeling
        this.messageTarget.textContent = data.notification
        this.alertTarget.classList.remove("d-none")
      } else if (this.notificationFeeling && this.notificationFeeling !== data.feeling) {
        this.dismiss()
      }
    } catch (error) {
      if (error.name !== "AbortError") {
        console.error("Tamagotchi status check failed", error)
      }
    } finally {
      if (!signal.aborted) this.checking = false
    }
  }

  statusUrl(dashboard) {
    const url = new URL(this.urlValue, window.location.origin)
    const gauge = dashboard?.querySelector("#dashboard-satisfaction")
    const pet = dashboard?.querySelector("#dashboard-pet")
    if (gauge) url.searchParams.set("dashboard_percent", gauge.getAttribute("aria-valuenow"))
    if (pet) url.searchParams.set("dashboard_feeling", pet.dataset.tamaFeeling)
    return url
  }

  dismiss() {
    this.notificationFeeling = null
    this.alertTarget.classList.add("d-none")
  }
}
