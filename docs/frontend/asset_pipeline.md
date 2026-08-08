# Asset Pipeline

How CSS, JavaScript, and static assets flow from source files to the browser.

## Overview

The app uses three tools — no bundler (Webpack, esbuild, etc.) required:

| Tool | Role |
|------|------|
| **Propshaft** | Serves assets from `app/assets/builds/` with digest fingerprinting |
| **Tailwind CSS** | Compiles `.css` entrypoints from `app/assets/tailwind/` into `app/assets/builds/` |
| **Importmap** | Maps ES module specifiers to URLs — no JS build step |

## Propshaft

Propshaft is the asset pipeline. It does two things:

1. **Serves** files from asset paths (`app/assets/builds/`, gem asset paths) in development
2. **Fingerprints** files (appends content digest to filenames) for production cache busting

Unlike Sprockets, Propshaft does not compile, concatenate, or transform anything. It expects pre-built files in `app/assets/builds/`. Tailwind handles CSS compilation; importmap handles JS module resolution.

There is no `config/assets.rb` or asset manifest to maintain.

## Tailwind CSS — Dual Entrypoint Build

The app has two independent Tailwind entrypoints:

| Entrypoint | Source | Output | Layout |
|-----------|--------|--------|--------|
| `application.css` | `app/assets/tailwind/application.css` | `app/assets/builds/tailwind.css` | `layouts/application.html.erb` |
| `admin.css` | `app/assets/tailwind/admin.css` | `app/assets/builds/admin.css` | `layouts/admin.html.erb` |

Each layout loads exactly one stylesheet. They share components via `app/assets/tailwind/shared/` but are compiled independently. See `docs/conventions/frontend/css_architecture.md` for the CSS directory structure and coding patterns.

### Development — Procfile.dev watchers

Both entrypoints are watched in development via `Procfile.dev`:

```
css:       bin/rails tailwindcss:watch
css_admin: bin/rails tailwindcss:watch_admin
```

The `tailwindcss:watch` task is provided by the `tailwindcss-rails` gem (builds `application.css`). The `tailwindcss:watch_admin` task is defined in `lib/tasks/tailwindcss.rake` (watches `admin.css`).

### Production — Rake task enhance

In production, `rails assets:precompile` triggers `tailwindcss:build` (from the gem), which builds `application.css`. A custom enhance hook in `lib/tasks/tailwindcss.rake` then invokes `tailwindcss:build_admin` to build `admin.css` with `--minify`:

```ruby
# lib/tasks/tailwindcss.rake
Rake::Task["tailwindcss:build"].enhance do
  Rake::Task["tailwindcss:build_admin"].invoke
end
```

This means `rails assets:precompile` builds both stylesheets automatically — no Dockerfile or deploy script changes needed.

### Production build chain

```
rails assets:precompile
  └── tailwindcss:build              (gem — builds application.css)
        └── tailwindcss:build_admin  (enhance hook — builds admin.css with --minify)
  └── Propshaft fingerprints everything in app/assets/builds/
```

In the Dockerfile, this runs as:

```dockerfile
RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile
```

The `SECRET_KEY_BASE_DUMMY=1` allows precompilation without real credentials during the Docker build stage.

## Importmap — Zero-Build JavaScript

JavaScript uses ES module import maps (`config/importmap.rb`) — no bundler, no `node_modules` in production.

### How pins work

```ruby
# config/importmap.rb

# Pin a single module by logical name
pin "application"                    # → app/javascript/application.js
pin "custom_turbo_stream_actions"    # → app/javascript/custom_turbo_stream_actions.js

# Pin all files in a directory (Stimulus controllers)
pin_all_from "app/javascript/controllers", under: "controllers"

# Pin a gem-served JS file (from the gem's asset path)
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@rails/activestorage", to: "activestorage.esm.js"

# Pin a vendored npm package
pin "@stimulus-components/clipboard", to: "@stimulus-components--clipboard.js"
```

### Gem-served vs vendored JS

| Source | How it works | When to use |
|--------|-------------|-------------|
| **Gem-served** | `pin "name", to: "file.js"` — Rails finds the file in the gem's asset path | When a Rails gem ships the JS (turbo-rails, stimulus-rails, activestorage) |
| **Vendored** | `bin/importmap pin <package>` — downloads into `vendor/javascript/` and adds the pin | Third-party npm packages not provided by a gem |

### Adding a new JS package

```bash
# Vendor an npm package (downloads to vendor/javascript/, adds pin to importmap.rb)
bin/importmap pin <package-name>

# Verify the pin was added
cat config/importmap.rb

# Audit for vulnerabilities
bin/importmap audit
```

The generator runs `bin/importmap pin` during Phase 4d to vendor third-party packages like `@stimulus-components/clipboard`.

### JavaScript entry point

`app/javascript/application.js` is the single JS entry point, loaded by both layouts via `<%= javascript_importmap_tags %>`:

```javascript
import "@hotwired/turbo-rails"
import "controllers"
import "custom_turbo_stream_actions"
import "railspress"

import * as ActiveStorage from "@rails/activestorage"
ActiveStorage.start()
```

`import "railspress"` enables host-page RailsPress behavior (for example inline CMS editing). RailsPress 1.2.x handles Lexxy wiring internally, so host apps should not manually pin `lexxy` in `config/importmap.rb` unless intentionally overriding defaults.

Both the application and admin layouts share the same JavaScript — only stylesheets differ.

## Stimulus Controllers

Stimulus controllers live in `app/javascript/controllers/`. They are auto-registered via eager loading — no manifest to maintain:

```javascript
// controllers/index.js
import { application } from "controllers/application"
import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading"
eagerLoadControllersFrom("controllers", application)
```

### Adding a new controller

1. Create `app/javascript/controllers/foo_bar_controller.js`
2. It's automatically registered as `data-controller="foo-bar"`

No imports to add, no index to update. The `eagerLoadControllersFrom` call discovers all controllers in the directory at runtime.

### Naming convention

File name maps to controller identifier by replacing underscores with hyphens and dropping `_controller`:

| File | Controller identifier |
|------|----------------------|
| `sidebar_controller.js` | `sidebar` |
| `mobile_menu_controller.js` | `mobile-menu` |
| `bulk_selection_controller.js` | `bulk-selection` |

## Layout Wiring Summary

```
layouts/application.html.erb
  ├── stylesheet_link_tag "tailwind"     → app/assets/builds/tailwind.css
  ├── stylesheet_link_tag "application"  → app/assets/builds/application.css
  └── javascript_importmap_tags          → app/javascript/application.js

layouts/admin.html.erb
  ├── stylesheet_link_tag "admin"        → app/assets/builds/admin.css
  └── javascript_importmap_tags          → app/javascript/application.js
```

## Adding a Third Entrypoint

If you need a third Tailwind entrypoint (e.g., for an embedded widget):

1. Create `app/assets/tailwind/widget.css` with `@import "tailwindcss"` and your imports
2. Add build and watch tasks to `lib/tasks/tailwindcss.rake` following the `admin` pattern
3. Enhance `tailwindcss:build` to invoke your new build task
4. Add a `css_widget: bin/rails tailwindcss:watch_widget` line to `Procfile.dev`
5. Reference it in your layout with `stylesheet_link_tag "widget"`
