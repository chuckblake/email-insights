import { Controller } from "@hotwired/stimulus"

// Lightbox controller for viewing images in a full-screen overlay
// Uses CSS View Transitions API for smooth animations when supported
//
// Usage:
//   <div data-controller="lightbox">
//     <div data-lightbox-target="slide" data-action="click->lightbox#open" data-index="0">
//       <img src="slide1.jpg">
//     </div>
//     <div data-lightbox-target="slide" data-action="click->lightbox#open" data-index="1">
//       <img src="slide2.jpg">
//     </div>
//   </div>
//
export default class extends Controller {
  static targets = ["slide"]

  connect() {
    this.currentIndex = 0
    this.createOverlay()
    this.bindKeys()
  }

  disconnect() {
    this.unbindKeys()
    this.overlay?.remove()
  }

  createOverlay() {
    this.overlay = document.createElement("div")
    this.overlay.className = "fixed inset-0 z-50 hidden"
    this.overlay.innerHTML = `
      <div class="absolute inset-0 bg-black/90 backdrop-blur-sm lightbox-backdrop"></div>
      <div class="absolute inset-0 flex items-center justify-center p-4 pointer-events-none">
        <img src="" alt="" class="max-h-[90vh] max-w-[90vw] object-contain rounded-lg shadow-2xl pointer-events-auto lightbox-image">
      </div>
      <button type="button" class="absolute top-4 right-4 text-white/80 hover:text-white transition-colors z-10 lightbox-close" aria-label="Close">
        <svg class="w-8 h-8" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12"/>
        </svg>
      </button>
      <button type="button" class="absolute left-4 top-1/2 -translate-y-1/2 text-white/80 hover:text-white transition-colors z-10 p-2 lightbox-prev" aria-label="Previous slide">
        <svg class="w-10 h-10" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7"/>
        </svg>
      </button>
      <button type="button" class="absolute right-4 top-1/2 -translate-y-1/2 text-white/80 hover:text-white transition-colors z-10 p-2 lightbox-next" aria-label="Next slide">
        <svg class="w-10 h-10" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7"/>
        </svg>
      </button>
      <div class="absolute bottom-4 left-1/2 -translate-x-1/2 text-white/80 text-sm font-medium z-10">
        <span class="lightbox-counter"></span>
      </div>
    `
    document.body.appendChild(this.overlay)

    // Bind events directly since overlay is outside controller scope
    this.overlay.querySelector(".lightbox-backdrop").addEventListener("click", () => this.close())
    this.overlay.querySelector(".lightbox-close").addEventListener("click", () => this.close())
    this.overlay.querySelector(".lightbox-prev").addEventListener("click", () => this.prev())
    this.overlay.querySelector(".lightbox-next").addEventListener("click", () => this.next())

    this.overlayImage = this.overlay.querySelector(".lightbox-image")
    this.counter = this.overlay.querySelector(".lightbox-counter")
  }

  bindKeys() {
    this.handleKeydown = this.handleKeydown.bind(this)
    document.addEventListener("keydown", this.handleKeydown)
  }

  unbindKeys() {
    document.removeEventListener("keydown", this.handleKeydown)
  }

  handleKeydown(event) {
    if (this.overlay.classList.contains("hidden")) return

    switch (event.key) {
      case "Escape":
        this.close()
        break
      case "ArrowLeft":
        this.prev()
        break
      case "ArrowRight":
        this.next()
        break
    }
  }

  open(event) {
    const index = parseInt(event.currentTarget.dataset.index, 10)
    this.currentIndex = index
    this.showSlide()

    // Use View Transitions API if supported
    if (document.startViewTransition) {
      document.startViewTransition(() => {
        this.overlay.classList.remove("hidden")
        document.body.classList.add("overflow-hidden")
      })
    } else {
      this.overlay.classList.remove("hidden")
      document.body.classList.add("overflow-hidden")
    }
  }

  close() {
    if (document.startViewTransition) {
      document.startViewTransition(() => {
        this.overlay.classList.add("hidden")
        document.body.classList.remove("overflow-hidden")
      })
    } else {
      this.overlay.classList.add("hidden")
      document.body.classList.remove("overflow-hidden")
    }
  }

  prev() {
    this.currentIndex = (this.currentIndex - 1 + this.slideTargets.length) % this.slideTargets.length
    this.showSlideWithTransition()
  }

  next() {
    this.currentIndex = (this.currentIndex + 1) % this.slideTargets.length
    this.showSlideWithTransition()
  }

  showSlide() {
    const slide = this.slideTargets[this.currentIndex]
    const img = slide.querySelector("img")
    if (img) {
      this.overlayImage.src = img.src
      this.overlayImage.alt = img.alt
    }
    this.counter.textContent = `${this.currentIndex + 1} / ${this.slideTargets.length}`
  }

  showSlideWithTransition() {
    if (document.startViewTransition) {
      document.startViewTransition(() => this.showSlide())
    } else {
      this.showSlide()
    }
  }

  // Open at specific index (called from carousel via custom event)
  openAt(event) {
    const index = event.detail?.index ?? 0
    this.currentIndex = index
    this.showSlide()
    this.overlay.classList.remove("hidden")
    document.body.classList.add("overflow-hidden")
  }

  // Open from URL (delegated click on analysis images)
  openFromUrl(event) {
    if (event.target.tagName !== "IMG") return

    const src = event.target.src
    if (!src.includes("decks.vcmatch.ai")) return

    const match = src.match(/slide[_-]?(\d+)/i)
    if (!match) return

    const index = parseInt(match[1], 10) - 1
    if (index >= 0 && index < this.slideTargets.length) {
      this.currentIndex = index
      this.showSlide()
      this.overlay.classList.remove("hidden")
      document.body.classList.add("overflow-hidden")
    }
  }
}
