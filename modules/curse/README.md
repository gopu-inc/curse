# Curse

Curse is a terminal UI framework written in Goscript. Its host boundary is
limited to terminal mode, terminal dimensions, and timed byte input in the
Goscript interpreter; widgets, event decoding, layout, rendering, and the app
loop live in Goscript.

## Requirements

- A Goscript build that includes the `curse_host_*` terminal primitives.
- A POSIX terminal for interactive raw-key input.

Rebuild Goscript from `../goscript` after the runtime change:

```sh
cd ../goscript
make
```

The `gd` found in `PATH` must be that rebuilt runtime; an older installed
binary does not provide Curse's terminal primitives.

## Quick start

```goscript
import curse

lt root = curse::column([
    curse::label("Hello from Goscript"),
    curse::id(curse::button("Press me"), "go"),
    curse::id(curse::label(""), "out")
])

fn on_event(event, root): bool {
    if (event[0] == "key" && event[1] == 113) { ret false }
    if (event[0] == "action" && event[4] == "go") { curse::set_text("out", "Pressed!") }
    ret true
}

curse::run(root, on_event)
```

Widgets are found **by id**: Goscript copies arrays by value, so the variables used
to build the tree are not the live widgets. See [docs/GUIDE.md](docs/GUIDE.md).

## What you get

- Widgets: label, paragraph (word wrap), button, input (scrolling, UTF-8), checkbox,
  progress, list (scrollbar), tabs, box (4 border styles), separator, spacer, pad.
- Layout: rows and columns with `fixed` and `flex` sizes.
- Input: keyboard, mouse (click, wheel), Shift+Tab, F-keys, resize.
- Styles: attributes, 24-bit colour with 256-colour fallback, five themes.
- Markdown viewer widget, tab looks (`curse::onglet`: top, boxed, pills, sidebar, steps, wizard).
- HTTP, JSON and GitHub clients (`curse::http`, `curse::json`, `curse::github`) — see `examples/ghcurse.gjs`.
- Incremental painting: an unchanged frame writes nothing.
- `main.gjs` is **Curse Studio**, a task manager showing all of it: run `gd -c curse`
  from the directory containing `curse/`, or install with `sudo golem install --local .`
  and run `curse`.

## Requirements

- A Goscript build that includes the `curse_host_*` terminal primitives
  (`cd ../goscript && make`; the `gd` in `PATH` must be that build).
- A POSIX terminal. Use a UTF-8 locale (`LANG=C.UTF-8`): the runtime measures text with C
  locale functions.

## Tests

```sh
make test       # engine, widgets, events, styles (non-interactive)
make test-pty   # runs Curse Studio in a pseudo-terminal (pip install pyte)
make sync       # refresh modules/curse, the vendored copy `import curse` resolves to
```

Package layout (details in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)): `src/core` (terminal, events, styles),
`src/ui` (engine, markdown, onglet), `src/net` (http, json, github), `src/legacy` (older cell-buffer API), `src/app.gjs`.
Notes on what is fast and slow in Goscript: [docs/PERFORMANCE.md](docs/PERFORMANCE.md).
Changes: [CHANGELOG.md](CHANGELOG.md).
