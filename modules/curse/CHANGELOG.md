# Changelog

## 0.2.0

### Fixed
- **Buttons, checkboxes and inputs now work from callbacks.** Goscript copies arrays by
  value, so the old pattern `curse::is_focused(increment)` looked at a variable that the
  widget tree no longer shared: `examples/complete.gjs` never reacted. Widgets are now
  addressed by id (`curse::id(...)`, `curse::set_text("status", ...)`) and the engine sends
  `action` / `change` events.
- Inserting or deleting in the middle of a text input no longer drops the text after the
  cursor (`gs_string_slice(text, start, "")` returns an empty string, not "to the end").
- Escape followed by another key no longer swallows that key.

### Added
- New UI engine (`src/ui.gjs`): flat state arena, incremental painting, id-based API.
- Widgets: `paragraph` (word wrap), `checkbox`, `progress`, `list` (scroll, scrollbar),
  `tabs`, `box` (4 border styles, title, focus highlight), `separator`, `spacer`, `pad`.
- Layout: `fixed(widget, n)` and `flex(widget, weight)` in rows and columns, alignment.
- Mouse: click to focus/activate, click list rows and tabs, wheel scrolls lists, click places
  the cursor in inputs.
- Keys: Shift+Tab, F1–F12, Insert, Ctrl+U / Ctrl+K in inputs; `start` event after loading.
- Styles (`src/style.gjs`): bold/dim/italic/underline/reverse, 24-bit colour with
  automatic 256-colour fallback, themes (`dark`, `light`, `ocean`, `terminal`, `mono`).
- `main.gjs` is now Curse Studio, a task manager built with the new widgets.
- `make test-pty`: end-to-end test in a pseudo-terminal; `make sync` refreshes `modules/curse`.
- `docs/PERFORMANCE.md`: what is cheap and what is slow in the Goscript interpreter.

### Changed
- `curse::run` uses the new engine (60 FPS cap, idle frames cost nothing). The previous
  renderer is available as `curse::run_legacy` and the `curse::widgets::*` modules.
- Root-level `is_focused`, `input_focused`, `focus_next` now take no widget argument
  (or an id); the old widget-array aliases (`value`, `focus`, `handle_key(root, ...)`)
  are removed from the root namespace because they could not work with value semantics.
- `make test` sets a UTF-8 locale, which fixes the "unicode cell widths" failure.
