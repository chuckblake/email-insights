---
title: Stimulus Controller Library
description: Catalog of all Stimulus controllers available in the generated app
category: application
applies_to: [stimulus, javascript, frontend]
last_updated: 2026-04-01
---

# Stimulus Controller Library

All controllers live in `app/javascript/controllers/` and are auto-registered by Stimulus. Use them via `data-controller="controller-name"` in your views.

For patterns and conventions, see `docs/conventions/hotwire/stimulus_patterns.md`.

## UI Primitives

### modal

Show/hide modal dialogs. Supports inline content or lazy-loaded backend content via Turbo Frames.

- **Targets:** `dialog`, `backdrop`, `panel`
- **Values:** `src` (String — URL for lazy loading), `autoOpen` (Boolean), `removeOnClose` (Boolean)
- **Methods:** `open()`, `close()`
- **Usage:** `data-action="click->modal#open"`

### slideout_panel

Slide-out panel for forms, detail views, and bulk operations. Loads content via Turbo Frame.

- **Targets:** `panel`, `overlay`, `frame`, `actionSelect`
- **Values:** `url` (String), `idParam` (String, default: "ids"), `bulkActionUrl` (String)
- **Methods:** `show()`, `openWithSrc()`, `closeOnSuccess()`

### panel

Generic persistent floating panel with localStorage state and URL param support.

- **Targets:** `trigger`, `panel`, `frame`
- **Values:** `storageKey` (String), `paramKey` (String), `startHidden` (Boolean, default: true)
- **Methods:** `toggle()`, `activate()`
- **Note:** Used by `dev_tools_controller` to activate all panels on the page.

### dropdown

Toggle dropdown menu with click-outside auto-close.

- **Targets:** `menu`
- **Methods:** `toggle()`, `open()`, `close()`

### tooltip

Hover/focus tooltips with configurable delay and position.

- **Values:** `content` (String), `position` (String, default: "top"), `delay` (Number, default: 200)
- **Methods:** `show()`, `hide()`

### lightbox

Full-screen image viewer with CSS View Transitions API support.

- **Targets:** `slide`
- **Methods:** `open()`, `next()`, `prev()`

### reveal

Toggle content visibility — supports simple show/hide, value-based matching (radios, selects, checkboxes), and lazy-loaded Turbo Frame content.

- **Targets:** `content`
- **Values:** `default` (String)
- **Methods:** `toggle()`, `match()`
- **Note:** The most versatile visibility controller. Extend it before creating new show/hide controllers.

### tabs

Switch between content panels with active/inactive styling.

- **Targets:** `tab`, `panel`
- **Values:** `index` (Number, default: 0)
- **Methods:** `switch()`, `showTab()`

## Forms

### textarea

Auto-resize textarea, submit on Enter (Shift+Enter for newlines), post-submit reset.

- **Targets:** `input`
- **Values:** `maxHeight` (Number, default: 150)
- **Methods:** `submitOnEnter()`, `resize()`, `reset()`
- **Usage:** See `docs/conventions/hotwire/stimulus_patterns.md` for full wiring example.

### form_reset

Clear form fields after successful Turbo submission.

- **Targets:** `field`
- **Methods:** `reset()`
- **Usage:** `data-action="turbo:submit-end->form-reset#reset"`

### char_count

Display live character count for text inputs.

- **Targets:** `input`, `count`
- **Values:** `max` (Number)
- **Methods:** `update()`

### clipboard

Copy text to clipboard with success feedback. Extends `@stimulus-components/clipboard`.

- **Values:** `successContent` (String, default: "Copied!"), `successDuration` (Number, default: 2000)

## Navigation

### sidebar

Collapsible admin sidebar with localStorage persistence.

- **Targets:** `sidebar`, `branding`, `label`
- **Values:** `collapsed` (Boolean, default: false), `storageKey` (String, default: "sidebar-collapsed")
- **Methods:** `toggle()`, `updateState()`

### mobile_menu

Mobile hamburger menu with overlay and Escape key support.

- **Targets:** `menu`, `hamburger`, `close`, `overlay`
- **Methods:** `toggle()`, `open()`, `close()`, `closeOnEscape()`

### escape_redirect

Navigate to a URL when Escape is pressed. Used on detail/edit pages to return to the index.

- **Values:** `url` (String)

### signin_toggle

Toggle between magic link and password sign-in forms on the login page.

- **Targets:** `magicLink`, `password`
- **Methods:** `showPassword()`, `showMagicLink()`

## Layout & Utility

### scroll_bottom

Auto-scroll container to bottom on connect and when DOM changes (via MutationObserver). Used for chat-style interfaces.

- **Methods:** `scrollToBottom()`

### notification

Auto-hiding flash notification with configurable delay.

- **Values:** `delay` (Number, default: 5000)
- **Methods:** `show()`, `hide()`

### dev_tools

Admin header button that activates all `panel` controllers on the page.

- **Outlets:** `panel`
- **Methods:** `activateAll()`

### bulk_selection

Multi-select with select-all checkbox, action bar, and count display.

- **Targets:** `selectAll`, `checkbox`, `actions`, `actionsBar`, `count`, `actionSelect`, `submitButton`
- **Methods:** `toggleAll()`, `toggle()`, `updateUI()`

## App Demo

### app_demo_chat

Chat message display with auto-reordering by timestamp and scroll-to-bottom.

- **Targets:** `container`, `messages`, `message`
- **Methods:** `reorderMessages()`, `scrollToBottom()`
- **Note:** App demo only — ships with `--app-demo` flag.

## Files

```
app/javascript/controllers/
├── application.js                 # Stimulus application setup
├── app_demo_chat_controller.js    # Chat display (app demo)
├── bulk_selection_controller.js   # Multi-select with actions
├── char_count_controller.js       # Character counting
├── clipboard_controller.js        # Copy to clipboard
├── dev_tools_controller.js        # Admin panel activator
├── dropdown_controller.js         # Dropdown menus
├── escape_redirect_controller.js  # Escape key navigation
├── form_reset_controller.js       # Post-submit field clearing
├── lightbox_controller.js         # Image viewer
├── mobile_menu_controller.js      # Mobile hamburger menu
├── modal_controller.js            # Modal dialogs
├── notification_controller.js     # Flash notifications
├── panel_controller.js            # Persistent floating panels
├── reveal_controller.js           # Visibility toggling
├── scroll_bottom_controller.js    # Auto-scroll
├── sidebar_controller.js          # Collapsible sidebar
├── signin_toggle_controller.js    # Login form toggle
├── slideout_panel_controller.js   # Slide-out panels
├── tabs_controller.js             # Tab switching
├── textarea_controller.js         # Textarea behaviors
└── tooltip_controller.js          # Hover tooltips
```
