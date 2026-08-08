---
title: "Active Storage Direct Uploads"
description: "Direct upload pattern for ActiveStorage with S3/R2 — progress tracking, CORS, security"
category: frontend
applies_to: [active_storage, uploads, direct_upload, s3, r2, file_upload, attachments]
last_updated: 2026-04-01
---

# Active Storage Direct Uploads

## The Middleman Problem

By default, file uploads flow through your Rails server:

```
Browser → Rails server (buffers entire file in memory) → S3/R2
```

This causes:
- **Memory spikes** — a 100MB upload consumes 100MB+ of server RAM
- **Blocked workers** — the Puma thread is tied up for the entire upload duration
- **Timeouts** — large files hit request timeout limits before the upload completes

## The Solution: Direct Uploads

ActiveStorage direct uploads bypass the server entirely for the file transfer:

```
Browser → S3/R2 (direct, via presigned URL)
Browser → Rails server (only the blob metadata, a few KB)
```

The server generates a presigned upload URL, the browser uploads directly to storage, and only the blob reference comes back to Rails.

## Model Setup

```ruby
class Document < ApplicationRecord
  has_one_attached :file
end
```

Enable direct uploads in the form:

```erb
<%= form.file_field :file, direct_upload: true %>
```

That's it for the basic setup. ActiveStorage handles presigned URL generation via its built-in `DirectUploadsController`.

## Progress Tracking with Stimulus

Direct uploads emit DOM events you can hook into with a Stimulus controller:

```javascript
// app/javascript/controllers/upload_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "progress", "status"]

  connect() {
    this.inputTarget.addEventListener("direct-upload:start", this.start.bind(this))
    this.inputTarget.addEventListener("direct-upload:progress", this.progress.bind(this))
    this.inputTarget.addEventListener("direct-upload:end", this.end.bind(this))
    this.inputTarget.addEventListener("direct-upload:error", this.error.bind(this))
  }

  start(event) {
    this.statusTarget.textContent = "Uploading..."
    this.progressTarget.style.width = "0%"
  }

  progress(event) {
    const { progress } = event.detail
    this.progressTarget.style.width = `${progress}%`
  }

  end(event) {
    this.statusTarget.textContent = "Upload complete"
    this.progressTarget.style.width = "100%"
  }

  error(event) {
    event.preventDefault()
    this.statusTarget.textContent = `Upload failed: ${event.detail.error}`
  }
}
```

### Upload Events Reference

| Event | `event.detail` | When |
|-------|----------------|------|
| `direct-upload:initialize` | `{ id, file }` | File selected, before upload starts |
| `direct-upload:start` | `{ id, file }` | Upload begins |
| `direct-upload:before-blob-request` | `{ id, file, xhr }` | Before presigned URL request |
| `direct-upload:before-storage-request` | `{ id, file, xhr }` | Before upload to storage |
| `direct-upload:progress` | `{ id, file, progress }` | Progress update (0-100) |
| `direct-upload:end` | `{ id, file }` | Upload complete |
| `direct-upload:error` | `{ id, file, error }` | Upload failed |

## CORS Configuration

Your storage bucket must allow direct uploads from the browser. For S3/R2:

```json
[
  {
    "AllowedHeaders": ["Content-Type", "Content-MD5", "Content-Disposition"],
    "AllowedMethods": ["PUT"],
    "AllowedOrigins": ["https://emailinsights.com"],
    "MaxAgeSeconds": 3600
  }
]
```

**For development**, add `http://localhost:3000` to `AllowedOrigins`.

**For Cloudflare R2**, set CORS rules in the R2 dashboard under the bucket's Settings tab.

## The Signed ID Gotcha

When a direct upload completes, the file field's value is a **signed blob ID** (not a regular integer ID). This is important to understand:

1. User selects a file → browser uploads directly to S3/R2
2. ActiveStorage creates a `Blob` record and returns a `signed_id`
3. The form submits with `signed_id` as the attachment value
4. Rails resolves the `signed_id` back to the blob and attaches it

**You don't need to handle this manually** — ActiveStorage's form helpers and strong parameters handle `signed_id` resolution transparently. But if you're building custom upload flows (e.g., API endpoints), use:

```ruby
# In your controller
blob = ActiveStorage::Blob.find_signed(params[:signed_id])
document.file.attach(blob)
```

## Security

### Content Type Validation

```ruby
class Document < ApplicationRecord
  has_one_attached :file

  validates :file, content_type: {
    in: %w[application/pdf image/png image/jpeg],
    message: "must be a PDF, PNG, or JPEG"
  }
end
```

Use the `activestorage-validator` gem or a custom validator for content type and size checks.

### File Size Limits

```ruby
validates :file, size: { less_than: 50.megabytes, message: "must be less than 50MB" }
```

**Also set limits at the storage level** — S3/R2 presigned URLs can include size constraints to prevent abuse even if client-side validation is bypassed.

### Additional Security Measures

- **Virus scanning** — for user-uploaded documents, consider scanning blobs after upload with a background job
- **Filename sanitization** — ActiveStorage handles this, but verify filenames don't contain path traversal characters if you expose them
- **Private URLs** — use `rails_blob_path(file, disposition: :attachment)` for downloads, which generates expiring signed URLs

## When to Use Direct Uploads vs Server-Side

| Scenario | Approach | Why |
|----------|----------|-----|
| Profile avatars (< 5MB) | Server-side | Simple, no CORS needed, fast enough |
| Document uploads (5-50MB) | Direct upload | Avoids memory pressure on workers |
| Large media files (> 50MB) | Direct upload | Essential — server would timeout |
| API uploads (machine-to-machine) | Server-side | No browser, no presigned URL benefit |
| Multiple file uploads | Direct upload | Parallel uploads, better UX |

**Rule of thumb**: if users upload files > 5MB or you handle concurrent uploads, use direct uploads.

## Files

| File | Purpose |
|------|---------|
| `app/javascript/controllers/upload_controller.js` | Stimulus controller for progress tracking |
| `config/storage.yml` | Storage service configuration (S3/R2 credentials) |
| `config/environments/production.rb` | `config.active_storage.service = :production` |
| `app/models/document.rb` | Model with `has_one_attached` and validations |
