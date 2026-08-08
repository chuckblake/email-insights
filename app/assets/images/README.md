# Images

Drop brand assets here. Referenced from `config/brand.yml`.

## Expected files

- `logo.svg` (preferred) or `logo.png` — site header logo. Path set in `config/brand.yml` → `logo.site`.
- Any additional marketing imagery the app needs.

## Favicons

Favicons live in `public/`, not here. Drop `favicon.ico`, `icon.svg`, `icon.png`, and `apple-touch-icon.png` into `public/` so they serve at the root path (`/favicon.ico`, etc.). `bin/setup_brand apply` reads that directory and wires the appropriate `<link>` tags into the application layout.

## Changing assets

After replacing a file here, run `bin/setup_brand apply` to update the logo partial and mailer header. See `docs/conventions/frontend/brand.md` for the full workflow.
