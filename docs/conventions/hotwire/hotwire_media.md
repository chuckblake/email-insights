# Hotwire Media


## Use native browser APIs first -- Stimulus bridges them to the DOM

| Need | API | Controller |
|------|-----|------------|
| Image preview before upload | `URL.createObjectURL()` | `image_preview_controller` |
| Picture-in-Picture video | `requestPictureInPicture()` | `pip_controller` |
| Visibility detection | `IntersectionObserver` | (various) |
| Native share dialog | `navigator.share()` | `share_controller` |
| Placeholder loading | Blurhash + `<canvas>` | `blurhash_controller` |

## Always feature-detect and hide UI for unsupported browsers

```javascript
// GOOD
connect() {
  if (!document.pictureInPictureEnabled) {
    this.buttonTarget.hidden = true
    return
  }
}

// BAD -- crashes in Firefox
connect() {
  this.videoTarget.requestPictureInPicture()
}
```

## Always revoke blob URLs and clean up observers in `disconnect()`

Turbo navigation removes elements without warning. Every controller MUST release resources.

```javascript
// GOOD -- image_preview_controller.js
connect() { this.blobUrls = [] }

disconnect() {
  this.blobUrls.forEach(url => URL.revokeObjectURL(url))
}

preview() {
  Array.from(this.inputTarget.files).forEach(file => {
    const url = URL.createObjectURL(file)
    this.blobUrls.push(url)
    const clone = this.templateTarget.content.cloneNode(true)
    clone.querySelector("img").src = url
    clone.querySelector("[data-filename]").textContent = file.name
    clone.querySelector("[data-filesize]").textContent =
      `${(file.size / 1024).toFixed(1)} KB`
    this.previewTarget.appendChild(clone)
  })
}
```

```erb
<div data-controller="image-preview">
  <input type="file" multiple accept="image/*"
         data-image-preview-target="input"
         data-action="change->image-preview#preview">
  <template data-image-preview-target="template">
    <div class="preview-item">
      <img width="200" height="200" alt="Preview">
      <span data-filename></span>
      <span data-filesize></span>
    </div>
  </template>
  <div data-image-preview-target="preview"></div>
</div>
```

```javascript
// BAD -- memory leak, blob URL never revoked
preview() {
  const url = URL.createObjectURL(file)
  img.src = url
}
```

## Throttle video progress saves -- never write on every `timeupdate` event

`timeupdate` fires 4-66 times per second. Use `setInterval` (5s) instead.

```javascript
// video_progress_controller.js
static values = { key: String }

connect() {
  const saved = localStorage.getItem(this.storageKey)
  if (saved) this.videoTarget.currentTime = parseFloat(saved)
  this.saveInterval = setInterval(() => this.save(), 5000)
}

disconnect() {
  this.save()
  clearInterval(this.saveInterval)
}

save() {
  localStorage.setItem(this.storageKey, this.videoTarget.currentTime)
}

get storageKey() { return `video-progress-${this.keyValue}` }
```

```javascript
// BAD -- excessive writes (4-66 times/sec)
this.videoTarget.addEventListener("timeupdate", () => {
  localStorage.setItem(this.key, this.videoTarget.currentTime)
})
```

## Use blurhash + canvas for placeholder loading with crossfade

```javascript
// blurhash_controller.js
static targets = ["canvas", "image"]
static values = { hash: String, width: Number, height: Number }

connect() {
  const pixels = decode(this.hashValue, this.widthValue, this.heightValue)
  const ctx = this.canvasTarget.getContext("2d")
  const imageData = ctx.createImageData(this.widthValue, this.heightValue)
  imageData.data.set(pixels)
  ctx.putImageData(imageData, 0, 0)
  this.canvasTarget.style.opacity = "1"
  this.imageTarget.style.opacity = "0"
}

imageLoaded() {
  this.imageTarget.style.opacity = "1"
  this.canvasTarget.style.opacity = "0"
}
```

```erb
<div data-controller="blurhash"
     data-blurhash-hash-value="<%= image.blurhash %>"
     data-blurhash-width-value="32" data-blurhash-height-value="32"
     class="relative">
  <canvas data-blurhash-target="canvas" width="32" height="32"
          class="absolute inset-0 w-full h-full transition-opacity duration-300">
  </canvas>
  <img data-blurhash-target="image"
       data-action="load->blurhash#imageLoaded"
       src="<%= image.url %>" width="<%= image.width %>" height="<%= image.height %>"
       loading="lazy" class="transition-opacity duration-300" alt="<%= image.alt %>">
</div>
```

## Keep one concern per controller -- separate upload, playback, streaming

```erb
<%# BAD -- one controller doing upload + playback + streaming %>

<%# GOOD -- separate controllers, composed on same element %>
<div data-controller="upload playback">
  <input type="file" data-action="change->upload#start">
  <video data-playback-target="video">
  <button data-action="playback#toggle">Play</button>
</div>
```

---

## Checklist

- [ ] Browser APIs used before reaching for libraries
- [ ] Feature detection before using PiP, Web Share, etc.
- [ ] Blob URLs revoked in `disconnect()`
- [ ] Observers disconnected in `disconnect()`
- [ ] Video progress throttled (setInterval), not on every `timeupdate`
- [ ] Image previews use `URL.createObjectURL()` + `<template>` cloning
- [ ] Blurhash canvas used as placeholder with crossfade on load
- [ ] One concern per controller (upload, playback, streaming separate)
