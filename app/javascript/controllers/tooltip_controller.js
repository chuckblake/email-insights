import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    content: { type: String, default: "" },
    position: { type: String, default: "top" },
    delay: { type: Number, default: 200 }
  }

  connect() {
    this.tooltip = null
    this.showTimeout = null
    this.boundShow = this.show.bind(this)
    this.boundHide = this.hide.bind(this)

    this.element.addEventListener("mouseenter", this.boundShow)
    this.element.addEventListener("mouseleave", this.boundHide)
    this.element.addEventListener("focusin", this.boundShow)
    this.element.addEventListener("focusout", this.boundHide)
  }

  disconnect() {
    this.element.removeEventListener("mouseenter", this.boundShow)
    this.element.removeEventListener("mouseleave", this.boundHide)
    this.element.removeEventListener("focusin", this.boundShow)
    this.element.removeEventListener("focusout", this.boundHide)
    this.hide()
  }

  show() {
    const text = this.contentValue || this.element.getAttribute("data-tooltip")
    if (!text) return

    if (this.showTimeout) clearTimeout(this.showTimeout)

    this.showTimeout = setTimeout(() => {
      this.createTooltip(text)
    }, this.delayValue)
  }

  hide() {
    if (this.showTimeout) {
      clearTimeout(this.showTimeout)
      this.showTimeout = null
    }

    if (this.tooltip) {
      this.tooltip.remove()
      this.tooltip = null
      this.element.removeAttribute("aria-describedby")
    }
  }

  createTooltip(text) {
    if (this.tooltip) return

    const id = `tooltip-${Math.random().toString(36).slice(2, 9)}`

    this.tooltip = document.createElement("div")
    this.tooltip.id = id
    this.tooltip.role = "tooltip"
    this.tooltip.className = "tooltip"
    this.tooltip.textContent = text

    document.body.appendChild(this.tooltip)
    this.element.setAttribute("aria-describedby", id)

    this.position()

    // Trigger reflow then show
    this.tooltip.offsetHeight
    this.tooltip.classList.add("tooltip--visible")
  }

  position() {
    if (!this.tooltip) return

    const rect = this.element.getBoundingClientRect()
    const tip = this.tooltip.getBoundingClientRect()
    const gap = 8
    const positions = this.positionCandidates()

    for (const pos of positions) {
      const coords = this.computeCoords(pos, rect, tip, gap)
      if (this.fitsViewport(coords, tip)) {
        this.tooltip.style.left = `${coords.left}px`
        this.tooltip.style.top = `${coords.top}px`
        this.tooltip.dataset.position = pos
        return
      }
    }

    // Fallback: use first position regardless of overflow
    const coords = this.computeCoords(positions[0], rect, tip, gap)
    this.tooltip.style.left = `${coords.left}px`
    this.tooltip.style.top = `${coords.top}px`
    this.tooltip.dataset.position = positions[0]
  }

  positionCandidates() {
    const preferred = this.positionValue
    const opposites = { top: "bottom", bottom: "top", left: "right", right: "left" }
    const fallbacks = ["top", "right", "bottom", "left"].filter(p => p !== preferred && p !== opposites[preferred])
    return [preferred, opposites[preferred], ...fallbacks]
  }

  computeCoords(position, rect, tip, gap) {
    switch (position) {
      case "top":
        return { left: rect.left + (rect.width - tip.width) / 2, top: rect.top - tip.height - gap }
      case "bottom":
        return { left: rect.left + (rect.width - tip.width) / 2, top: rect.bottom + gap }
      case "left":
        return { left: rect.left - tip.width - gap, top: rect.top + (rect.height - tip.height) / 2 }
      case "right":
        return { left: rect.right + gap, top: rect.top + (rect.height - tip.height) / 2 }
      default:
        return { left: rect.left, top: rect.top - tip.height - gap }
    }
  }

  fitsViewport(coords, tip) {
    return (
      coords.left >= 0 &&
      coords.top >= 0 &&
      coords.left + tip.width <= window.innerWidth &&
      coords.top + tip.height <= window.innerHeight
    )
  }
}
