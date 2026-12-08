// app/javascript/controllers/snake_controller.js
import { Controller } from "@hotwired/stimulus"

const W = 17, H = 15, S = 24, STEP = 130, DPR = 2
const TAPS_TO_ASK = 5     // taps on the pet before it asks to play
const TAP_GAP = 800       // ms allowed between two taps

export default class extends Controller {
  static targets = ["overlay", "canvas", "score", "message", "unlock", "speech", "ask"]
  static values = {
    goal: { type: Number, default: 25 }, // apples needed (set in the partial)
    unlocked: Boolean,                   // player already owns the Snake hat (from the DB)
    rewardUrl: String                    // POST /purchases/snake_reward
  }

  connect() {
    this.ctx = this.canvasTarget.getContext("2d")
    this.canvasTarget.width = W * S * DPR
    this.canvasTarget.height = H * S * DPR
    this.canvasTarget.style.width = `${W * S}px`
    this.canvasTarget.style.height = `${H * S}px`

    this.unlocked = this.unlockedValue

    this.onKey = this.onKey.bind(this)
    this.frame = this.frame.bind(this)
    this.running = false
  }

  disconnect() {
    this.stop()
    clearTimeout(this.laterTimer)
  }

  // ---------- Pet: 5 quick taps -> "wanna play something cool?" ----------
  petTap() {
    if (!this.askTarget.hidden) return
    const now = performance.now()
    this.taps = now - (this.lastTap || 0) < TAP_GAP ? (this.taps || 0) + 1 : 1
    this.lastTap = now
    if (this.taps >= TAPS_TO_ASK) {
      this.taps = 0
      this.ask()
    }
  }

  ask() {
    this.restoreSpeech()
    this.speechTarget.hidden = true
    this.askTarget.hidden = false
    this.askTarget.querySelector("button")?.focus()
  }

  // YES -> play Snake
  accept() {
    this.hideAsk()
    this.open()
  }

  // NO -> the pet says "maybe later", then its usual sentence comes back
  decline() {
    this.hideAsk()
    this.originalSpeech = this.speechTarget.textContent
    this.speechTarget.textContent = "Okay... maybe later!"
    this.laterTimer = setTimeout(() => this.restoreSpeech(), 2500)
  }

  hideAsk() {
    this.askTarget.hidden = true
    this.speechTarget.hidden = false
  }

  restoreSpeech() {
    clearTimeout(this.laterTimer)
    if (this.originalSpeech != null) this.speechTarget.textContent = this.originalSpeech
    this.originalSpeech = null
  }

  // ---------- Open / close ----------
  open() {
    this.overlayTarget.classList.add("on")
    document.addEventListener("keydown", this.onKey)
    document.body.style.overflow = "hidden"
    this.reset()
    if (!this.running) {
      this.running = true
      requestAnimationFrame(this.frame)
    }
  }

  close() {
    this.stop()
    this.overlayTarget.classList.remove("on")
    this.unlockTarget.classList.remove("on")
  }

  stop() {
    this.running = false
    document.removeEventListener("keydown", this.onKey)
    document.body.style.overflow = ""
  }

  continue() {
    this.unlockTarget.classList.remove("on")
    this.paused = false
    this.last = performance.now()
  }

  // "Equip": the server puts the hat on, then the page reloads to show it on the Tama
  async equip(e) {
    e.currentTarget.disabled = true // no double click while the request runs
    await this.sendReward(true)
    window.location.reload()
  }

  // ---------- Server: save the hat in the database ----------
  async sendReward(equip) {
    const token = document.querySelector('meta[name="csrf-token"]')?.content
    try {
      const response = await fetch(this.rewardUrlValue, {
        method: "POST",
        headers: { "Content-Type": "application/json", "Accept": "application/json", "X-CSRF-Token": token },
        body: JSON.stringify({ equip: equip ? "1" : "" })
      })
      return response.ok
    } catch (error) {
      return false
    }
  }

  // ---------- Input: keyboard ----------
  onKey(e) {
    if (e.key === "Escape") return this.close()
    if (this.paused) return
    // e.code = physical key: works with Caps Lock, Shift and any keyboard layout
    const k = {
      ArrowUp: "u", ArrowDown: "d", ArrowLeft: "l", ArrowRight: "r",
      KeyW: "u", KeyS: "d", KeyA: "l", KeyD: "r"
    }[e.code]
    if (!k) return
    e.preventDefault()
    this.turn(k)
  }

  // ---------- Input: touch buttons ----------
  press(e) {
    e.preventDefault()
    if (this.paused) return
    this.turn(e.currentTarget.dataset.dir)
  }

  // ---------- Input: swipe ----------
  touchStart(e) {
    const t = e.changedTouches[0]
    this.tx = t.clientX
    this.ty = t.clientY
  }

  touchEnd(e) {
    if (this.paused || this.tx == null) return
    const t = e.changedTouches[0]
    const dx = t.clientX - this.tx, dy = t.clientY - this.ty
    this.tx = null
    if (Math.max(Math.abs(dx), Math.abs(dy)) < 24) return
    if (Math.abs(dx) > Math.abs(dy)) this.turn(dx > 0 ? "r" : "l")
    else this.turn(dy > 0 ? "d" : "u")
  }

  // ---------- Game logic ----------
  reset() {
    this.sn = [{ x: 5, y: 7 }, { x: 4, y: 7 }, { x: 3, y: 7 }]
    this.prev = this.sn.map(p => ({ ...p }))
    this.dir = { x: 1, y: 0 }
    this.queue = []
    this.food = { x: 12, y: 7 }
    this.score = 0
    this.scoreTarget.textContent = 0
    this.wait = true
    this.paused = false
    this.dead = false
    this.parts = []
    this.bornAt = performance.now()
    this.lastT = 1
    this.messageTarget.style.display = "block"
  }

  turn(k) {
    const m = { u: { x: 0, y: -1 }, d: { x: 0, y: 1 }, l: { x: -1, y: 0 }, r: { x: 1, y: 0 } }[k]
    if (!m) return
    const ref = this.queue.length ? this.queue[this.queue.length - 1] : this.dir
    if (m.x === -ref.x && m.y === -ref.y) return
    if (!(m.x === ref.x && m.y === ref.y) && this.queue.length < 2) this.queue.push(m)
    if (this.wait) { this.wait = false; this.last = performance.now(); this.messageTarget.style.display = "none" }
  }

  placeFood() {
    do {
      this.food = { x: Math.floor(Math.random() * W), y: Math.floor(Math.random() * H) }
    } while (this.sn.some(p => p.x === this.food.x && p.y === this.food.y))
    this.bornAt = performance.now()
  }

  burst() {
    const fx = this.food.x * S + S / 2, fy = this.food.y * S + S / 2
    for (let i = 0; i < 10; i++) {
      const a = Math.random() * 6.28, v = 1 + Math.random() * 2
      this.parts.push({ x: fx, y: fy, vx: Math.cos(a) * v, vy: Math.sin(a) * v, l: 1 })
    }
  }

  tick(now) {
    this.dir = this.queue.length ? this.queue.shift() : this.dir
    const h = { x: this.sn[0].x + this.dir.x, y: this.sn[0].y + this.dir.y }
    const hitsSelf = this.sn.slice(0, -1).some(p => p.x === h.x && p.y === h.y)
    if (h.x < 0 || h.y < 0 || h.x >= W || h.y >= H || hitsSelf) {
      this.dead = true
      this.deadAt = now
      return
    }
    const old = this.sn.map(p => ({ ...p }))
    this.prev = old
    this.sn.unshift(h)
    if (h.x === this.food.x && h.y === this.food.y) {
      this.prev = old.concat([{ ...old[old.length - 1] }]) // tail stays put -> snake grows
      this.score++
      this.scoreTarget.textContent = this.score
      this.burst()
      this.placeFood()
      if (this.score >= this.goalValue && !this.unlocked) this.unlockItem()
    } else {
      this.sn.pop()
    }
  }

  unlockItem() {
    this.unlocked = true
    this.paused = true
    this.sendReward(false) // saves the hat in the DB -> it shows up in the shop
    this.unlockTarget.classList.add("on")
  }

  // ---------- Rendering ----------
  frame(ts) {
    if (!this.running) return
    ts = Math.max(ts, performance.now())
    if (!this.wait && !this.paused && !this.dead && ts - this.last >= STEP) {
      this.last = ts
      this.tick(ts)
    }
    if (this.dead && ts - this.deadAt > 700) this.reset()
    let t = this.lastT
    if (this.dead || this.wait) t = 1
    else if (!this.paused) t = Math.max(0, Math.min(1, (ts - this.last) / STEP))
    this.lastT = t
    this.draw(t, ts)
    requestAnimationFrame(this.frame)
  }

  // Head glides forward, body goes through the cell centers, tail glides after it
  snakePath(t) {
    const center = p => ({ x: p.x * S + S / 2, y: p.y * S + S / 2 })
    const glide = (a, b) => ({ x: (a.x + (b.x - a.x) * t) * S + S / 2, y: (a.y + (b.y - a.y) * t) * S + S / 2 })
    const n = this.sn.length
    const raw = [glide(this.prev[0], this.sn[0])]
    for (let i = 0; i < n - 1; i++) raw.push(center(this.prev[i]))
    raw.push(glide(this.prev[n - 1], this.sn[n - 1]))
    return raw.filter((p, i) => i === 0 || Math.abs(p.x - raw[i - 1].x) > .01 || Math.abs(p.y - raw[i - 1].y) > .01)
  }

  // Like Google Snake: straight between the cells, a quarter circle in every corner.
  // arcTo rounds each corner with a radius of half a cell, so the curve starts and
  // ends exactly on the cell edges. Near the head and tail the radius shrinks so the
  // curve never reaches past the gliding end.
  strokeBody(pts, dy) {
    const c = this.ctx
    c.beginPath()
    c.moveTo(pts[0].x, pts[0].y + dy)
    for (let i = 1; i < pts.length - 1; i++) {
      const a = pts[i - 1], b = pts[i], n = pts[i + 1]
      const r = Math.min(S / 2, Math.hypot(b.x - a.x, b.y - a.y), Math.hypot(n.x - b.x, n.y - b.y))
      c.arcTo(b.x, b.y + dy, n.x, n.y + dy, r)
    }
    const end = pts[pts.length - 1]
    c.lineTo(end.x, end.y + dy)
    c.stroke()
  }

  draw(t, now) {
    const c = this.ctx
    c.setTransform(DPR, 0, 0, DPR, 0, 0)
    if (this.dead) c.translate((Math.random() - .5) * 4, (Math.random() - .5) * 4)

    // Checkerboard
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      c.fillStyle = (x + y) % 2 ? "#2a2f4a" : "#2f3555"
      c.fillRect(x * S, y * S, S, S)
    }

    // Apple with pop-in
    const e = Math.max(0, Math.min(1, (now - this.bornAt) / 280)), c1 = 1.70158, c3 = c1 + 1
    const s = Math.max(0, 1 + c3 * Math.pow(e - 1, 3) + c1 * Math.pow(e - 1, 2))
    const fx = this.food.x * S + S / 2, fy = this.food.y * S + S / 2 + 1
    c.fillStyle = "rgba(0,0,0,.25)"; c.beginPath(); c.ellipse(fx, fy + 9 * s, 8 * s, 3 * s, 0, 0, 7); c.fill()
    c.fillStyle = "#e7422f"; c.beginPath(); c.arc(fx, fy, 9 * s, 0, 7); c.fill()
    c.fillStyle = "#5fae3a"; c.beginPath(); c.ellipse(fx + 3 * s, fy - 10 * s, 4 * s, 2 * s, -.5, 0, 7); c.fill()

    // Snake (shadow, then body)
    const pts = this.snakePath(t)
    c.lineCap = "round"; c.lineJoin = "round"; c.lineWidth = S - 6
    c.strokeStyle = "rgba(0,0,0,.3)"
    this.strokeBody(pts, 2)
    c.strokeStyle = "#a8e6e0"
    this.strokeBody(pts, 0)

    // Eyes
    const hd = pts[0], px = -this.dir.y, py = this.dir.x
    ;[-1, 1].forEach(k => {
      const ex = hd.x + this.dir.x * 3 + px * k * 5, ey = hd.y + this.dir.y * 3 + py * k * 5
      c.fillStyle = "#fff"; c.beginPath(); c.arc(ex, ey, 4.2, 0, 7); c.fill()
      c.fillStyle = "#1d1646"; c.beginPath(); c.arc(ex + this.dir.x * 1.6, ey + this.dir.y * 1.6, 2, 0, 7); c.fill()
    })

    // Particles
    this.parts = this.parts.filter(p => p.l > 0)
    this.parts.forEach(p => {
      p.x += p.vx; p.y += p.vy; p.l -= .05
      c.fillStyle = `rgba(231,66,47,${Math.max(0, p.l).toFixed(2)})`
      c.beginPath(); c.arc(p.x, p.y, Math.max(0, 3 * p.l + 1), 0, 7); c.fill()
    })

    if (this.dead) { c.fillStyle = "rgba(231,66,47,.22)"; c.fillRect(0, 0, W * S, H * S) }
    c.setTransform(1, 0, 0, 1, 0, 0)
  }
}
