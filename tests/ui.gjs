import .src.ui.engine as engine
import .src.core.event as events
import .src.core.style as palette

// Non-interactive checks of the UI engine: no terminal needed.
muts failures = [0]

fn check(name: string, ok: bool) {
    if (ok) { print("OK " + name + "\n") }
    else {
        print("FAIL " + name + "\n")
        failures[0] = failures[0] + 1
    }
}

fn sample_tree(): array {
    ret engine::column([
        engine::id(engine::label("Title"), "title"),
        engine::fixed(engine::row([engine::id(engine::button("A"), "a"), engine::id(engine::button("B"), "b")]), 1),
        engine::flex(engine::box("Panel", engine::column([
            engine::id(engine::label("inside"), "inside"),
            engine::id(engine::paragraph("one two three four five six seven eight nine ten"), "para")
        ])), 1),
        engine::id(engine::label("footer"), "footer")
    ])
}

// ---- layout ----
engine::load(sample_tree())
engine::layout(20, 12)
lt title_rect = engine::rect_of("title")
lt footer_rect = engine::rect_of("footer")
lt b_rect = engine::rect_of("b")
lt para_rect = engine::rect_of("para")
check("layout: auto child takes natural height", title_rect[1] == 0 && title_rect[3] == 1)
check("layout: row splits width equally", b_rect[0] == 10 && b_rect[2] == 10)
check("layout: flex box fills, footer stays at the bottom", footer_rect[1] == 11)
check("layout: box insets its children by the border", para_rect[0] == 1 && para_rect[2] == 18)
check("layout: paragraph height follows wrapping", para_rect[3] == 3)
check("layout: unknown id has no rectangle", engine::rect_of("missing").len() == 0)

// ---- text ----
lt wrapped = engine::wrap("abcdefghijklmnopqrstuvwxyz", 10)
check("wrap: long word is cut", wrapped.len() == 3 && wrapped[0] == "abcdefghij" && wrapped[2] == "uvwxyz")
check("wrap: words fill lines", engine::wrap("one two three four", 9).len() == 3 && engine::wrap("one two three four", 18).len() == 1)
check("wrap: newline breaks", engine::wrap("ab\n\ncd", 10).len() == 3)
check("wrap: wide characters count two cells", engine::wrap("界界界界界", 6).len() == 2)

// ---- incremental rendering ----
engine::load(sample_tree())
lt first_frame = engine::render(20, 12)
check("render: first frame draws", first_frame.len() > 500)
check("render: unchanged interface emits nothing", engine::render(20, 12) == "")
engine::set_text("title", "Changed")
lt small = engine::render(20, 12)
check("render: one label change is a small update", small.len() > 0 && small.len() < 120)
engine::set_text("inside", "inner")
check("render: change inside a box stays local", engine::render(20, 12).len() < 120)
check("render: resize repaints everything", engine::render(30, 14).len() > 500)

// ---- focus and keys ----
engine::load(engine::column([
    engine::id(engine::button("One"), "one"),
    engine::id(engine::input("name"), "name"),
    engine::id(engine::checkbox("Flag"), "flag"),
    engine::id(engine::list(["x", "y", "z"]), "items")
]))
engine::layout(30, 10)
check("focus: starts on the first focusable", engine::focused_id() == "one")
engine::handle_key(9, "")
check("focus: Tab moves forward", engine::focused_id() == "name")
engine::handle_key(1010, "")
check("focus: Shift+Tab moves back", engine::focused_id() == "one")
engine::handle_key(1010, "")
check("focus: Shift+Tab wraps", engine::focused_id() == "items")
engine::focus_id("one")
engine::handle_key(13, "")
lt pressed = engine::next_event()
check("button: Enter produces an action", pressed[0] == "action" && pressed[4] == "one")
check("event queue empties", !engine::has_event())

// ---- text input, including editing in the middle (regression) ----
engine::focus_id("name")
engine::handle_key(104, "h")
engine::handle_key(105, "i")
engine::handle_key(33, "!")
check("input: typing appends", engine::text_of("name") == "hi!")
engine::handle_key(1004, "")
engine::handle_key(1004, "")
engine::handle_key(120, "x")
check("input: insert in the middle keeps the tail", engine::text_of("name") == "hxi!")
engine::handle_key(127, "")
check("input: backspace in the middle keeps the tail", engine::text_of("name") == "hi!")
engine::handle_key(1007, "")
check("input: delete removes the next character", engine::text_of("name") == "h!")
engine::handle_key(233, "é")
check("input: multibyte text", engine::text_of("name") == "hé!")
engine::handle_key(127, "")
check("input: backspace removes a whole multibyte character", engine::text_of("name") == "h!")
engine::handle_key(21, "")
check("input: Ctrl+U clears before the cursor", engine::text_of("name") == "!")
engine::handle_key(13, "")
lt submitted = engine::next_event()
check("input: Enter submits", submitted[0] == "action" && submitted[4] == "name" && submitted[1] == 13)
engine::set_text("name", "reset")
check("input: set_text replaces the value", engine::text_of("name") == "reset")

// ---- checkbox ----
engine::focus_id("flag")
engine::handle_key(32, " ")
lt toggled = engine::next_event()
check("checkbox: Space toggles and reports a change", engine::checked("flag") && toggled[0] == "change" && toggled[1] == 1)
engine::set_checked("flag", false)
check("checkbox: set_checked", !engine::checked("flag"))

// ---- list ----
engine::focus_id("items")
engine::handle_key(1002, "")
lt moved = engine::next_event()
check("list: Down selects the next row", engine::selected("items") == 1 && moved[0] == "change")
engine::handle_key(1006, "")
check("list: End selects the last row", engine::selected_text("items") == "z")
engine::handle_key(1002, "")
check("list: selection stops at the end", engine::selected("items") == 2)
engine::set_items("items", ["a", "b"])
check("list: set_items clamps the selection", engine::selected("items") == 1 && engine::item_count("items") == 2)
check("list: item_at", engine::item_at("items", 0) == "a")

// ---- tabs ----
engine::load(engine::id(engine::tabs(["One", "Two"], [
    engine::column([engine::id(engine::button("p1"), "p1")]),
    engine::column([engine::id(engine::button("p2"), "p2"), engine::id(engine::input("x"), "p2input")])
]), "tabs"))
engine::layout(30, 6)
check("tabs: starts on the tab header", engine::focused_id() == "tabs")
engine::handle_key(1003, "")
check("tabs: Right switches page", engine::selected("tabs") == 1)
lt tab_change = engine::next_event()
check("tabs: switching reports a change", tab_change[0] == "change" && tab_change[1] == 1)
engine::handle_key(9, "")
check("tabs: focus follows the visible page", engine::focused_id() == "p2")

// ---- mouse ----
engine::load(engine::column([
    engine::id(engine::button("Left"), "left"),
    engine::id(engine::list(["a", "b", "c"]), "rows")
]))
engine::layout(20, 6)
engine::handle_mouse(0, 2, 0, "press")
lt clicked = engine::next_event()
check("mouse: clicking a button focuses it and acts", engine::focused_id() == "left" && clicked[0] == "action")
engine::handle_mouse(0, 3, 2, "press")
check("mouse: clicking a list row selects it", engine::selected("rows") == 1 && engine::focused_id() == "rows")
engine::handle_mouse(65, 3, 2, "wheel")
check("mouse: wheel moves the selection", engine::selected("rows") == 2)
engine::handle_mouse(0, 19, 5, "press")
check("mouse: clicking empty space is harmless", engine::focused_id() == "rows")

// ---- event decoding ----
lt click = events::parse_csi("<0;10;5", 77)
check("events: SGR mouse press", click[0] == "mouse" && click[2] == 9 && click[3] == 4 && click[4] == "press")
check("events: SGR mouse release", events::parse_csi("<0;10;5", 109)[4] == "release")
check("events: wheel up/down", events::parse_csi("<64;1;1", 77)[1] == 64 && events::parse_csi("<65;1;1", 77)[1] == 65)
check("events: Shift+Tab", events::parse_csi("", 90)[1] == 1010)
check("events: Delete / Page Down", events::parse_csi("3", 126)[1] == 1007 && events::parse_csi("6", 126)[1] == 1009)
check("events: F5 and F12", events::parse_csi("15", 126)[1] == 1105 && events::parse_csi("24", 126)[1] == 1112)
check("events: modified arrows still decode", events::parse_csi("1;5", 65)[1] == 1001)
check("events: unknown sequences are not keys", events::parse_csi("", 73)[0] == "unknown")
check("events: Enter normalised", events::decode_byte(10, 0)[1] == 13)

// ---- styles ----
check("style: default colors", palette::sgr(-1, -1, 0) == "\033[0;39;49m")
check("style: attributes and ANSI colors", palette::sgr(1, 4, 17) == "\033[0;1;7;31;44m")
check("style: truecolor", palette::sgr(palette::rgb(10, 20, 30), -1, 0) == "\033[0;38;2;10;20;30;49m")
palette::set_truecolor(false)
check("style: truecolor falls back to 256 colors", palette::sgr(palette::rgb(255, 0, 0), -1, 0) == "\033[0;38;5;196;49m")
palette::set_truecolor(true)
check("style: themes", palette::use_theme("light") && palette::theme_color(0) == 4 && palette::use_theme("dark") && !palette::use_theme("nope"))

if (failures[0] > 0) {
    print("" + failures[0] + " check(s) failed\n")
    exit(1)
}
print("all ui checks passed\n")
