# Brand

> For CSS architecture (entrypoints, import order, BEM naming), see [`css_architecture.md`](css_architecture.md). For asset pipeline mechanics, see [`docs/frontend/asset_pipeline.md`](../../frontend/asset_pipeline.md).

This app ships with a two-file brand system: one file for Rails wiring, one file for design tokens, plus `bin/setup_brand` to bridge them.

## Two files, one source of truth each

**`config/brand.yml`** — Rails-specific wiring. What the app looks like *to Rails*: display name, logo file path, favicon directory, mailer header, support email. Edited by humans or by `bin/setup_brand init`. Committed.

**`DESIGN.md`** — Design tokens. Colors, typography, spacing, motion. Owned by [Impeccable](https://impeccable.style) and created/updated by running `/impeccable teach` in Claude Code. Committed.

Never put colors in `brand.yml`. Never put logo paths in `DESIGN.md`. Each file owns exactly one concern so neither can drift from the other.

## `bin/setup_brand`

```bash
bin/setup_brand          # Review current state
bin/setup_brand apply    # Write derived files from brand.yml + DESIGN.md
```

`config/brand.yml` is edited by hand — it's short, heavily commented, and doesn't need a wizard. `apply` is the only mode that writes to the app. It reads `brand.yml` and `DESIGN.md` and regenerates:

| Derived file | Source |
|---|---|
| `app/assets/tailwind/application/theme.css` | `DESIGN.md` → `colors:` block |
| `app/views/shared/header/_logo.html.erb` | `brand.yml` → `logo`, `app.display_name` |
| `app/views/shared/mailer/_header.html.erb` | `brand.yml` → `logo.mailer_url`, `app.display_name` |
| Favicon `<link>` tags in `application.html.erb` | `brand.yml` → `favicon.dir` + what's on disk |

All managed regions are delimited by `SETUP_BRAND:BEGIN` / `SETUP_BRAND:END` markers. Anything outside those markers is left untouched on `apply`.

## Workflow for a new app

1. Run `/impeccable teach` in Claude Code. Answer the prompts. Impeccable writes `PRODUCT.md` and `DESIGN.md` with freeform editorial token names (e.g. `editorial-magenta`, `warm-ash-cream`).
2. Open `config/brand.yml` and fill in:
   - `app.display_name`, `app.tagline`, `copy.support_email` — your Rails-side copy.
   - `color_mapping:` — map each semantic slot (`primary`, `accent`, `foreground`, etc.) to the token name Impeccable chose in `DESIGN.md`. If you don't map a slot, its current value in `theme.css` stays.
3. Drop your logo in `app/assets/images/` (e.g. `logo.svg`) and your favicon set in `public/` (`favicon.ico`, `icon.svg`, `icon.png`, `apple-touch-icon.png`).
4. Run `bin/setup_brand` to review what will happen. Then `bin/setup_brand apply` to regenerate `theme.css`, the logo partial, the mailer header, and the favicon tags.
5. Review the diff. Commit.

## Iterating on brand

**Changing colors:** edit `DESIGN.md` (or re-run `/impeccable teach`) to change the actual values, then `bin/setup_brand apply`. If you rename a token in `DESIGN.md`, update `config/brand.yml` → `color_mapping:` to match. Never edit the managed `@theme inline` block in `theme.css` by hand — the next `apply` will overwrite it. The second (unmarked) block in `theme.css` is free to edit.

**Changing logo:** replace the file in `app/assets/images/`. If the filename is the same, no config change needed — just commit the new image. If the filename changed, update `logo.site` in `config/brand.yml` and run `apply`.

**Changing app name:** update `app.display_name` in `config/brand.yml` and run `apply`. This updates the header logo text and the mailer header.

## Agents

`config/brand.yml` is plain YAML and `DESIGN.md` is markdown with YAML frontmatter — both are trivially editable by an AI agent. After editing either file, an agent must run `bin/setup_brand apply` to propagate changes. Direct edits to `theme.css`, `_logo.html.erb`, or `_header.html.erb` inside the `SETUP_BRAND` markers will be overwritten on the next `apply` — edit the source files, not the derived ones.

Use Impeccable's commands (`/impeccable critique`, `/impeccable audit`, `/impeccable polish`) to review design work against the context in `PRODUCT.md` and the tokens in `DESIGN.md`.

## Checklist

- [ ] `config/brand.yml` contains only Rails wiring (no colors, no typography)
- [ ] `DESIGN.md` contains design tokens (ran `/impeccable teach` at least once)
- [ ] `PRODUCT.md` contains brand context (audience, personality, anti-references)
- [ ] Logo file present in `app/assets/images/` and referenced by `logo.site`
- [ ] Favicon files present in `favicon.dir` (ico, svg, png, apple-touch)
- [ ] Ran `bin/setup_brand apply` and committed the derived diff
- [ ] Did not hand-edit `theme.css`, `_logo.html.erb`, `_header.html.erb` inside `SETUP_BRAND` markers
