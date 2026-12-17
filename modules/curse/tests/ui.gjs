import .src.ui as ui
import .src.event as events
import .src.style as palette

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
    ret ui::column([
        ui::id(ui::label("Title"), "title"),
        ui::fixed(ui::row([ui::id(ui::button("A"), "a"), ui::id(ui::button("B"), "b")]), 1),
        ui::flex(ui::box("Panel", ui::column([
            ui::id(ui::label("inside"), "inside"),
            ui::id(ui::paragraph("one two three four five six seven eight nine ten"), "para")
        ])), 1),
        ui::id(ui::label("footer"), "footer")
    ])
}

// ---- layout ----
ui::load(sample_tree())
ui::layout(20, 12)
lt title_rect = ui::rect_of("title")
lt footer_rect = ui::rect_of("footer")
lt b_rect = ui::rect_of("b")
lt para_rect = ui::rect_of("para")
check("layout: auto child takes natural height", title_rect[1] == 0 && title_rect[3] == 1)
check("layout: row splits width equally", b_rect[0] == 10 && b_rect[2] == 10)
check("layout: flex box fills, footer stays at the bottom", footer_rect[1] == 11)
check("layout: box insets its children by the border", para_rect[0] == 1 && para_rect[2] == 18)
check("layout: paragraph height follows wrapping", para_rect[3] == 3)
check("layout: unknown id has no rectangle", ui::rect_of("missing").len() == 0)

// ---- text ----
lt wrapped = ui::wrap("abcdefghijklmnopqrstuvwxyz", 10)
check("wrap: long word is cut", wrapped.len() == 3 && wrapped[0] == "abcdefghij" && wrapped[2] == "uvwxyz")
check("wrap: words fill lines", ui::wrap("one two three four", 9).len() == 3 && ui::wrap("one two three four", 18).len() == 1)
check("wrap: newline breaks", ui::wrap("ab\n\ncd", 10).len() == 3)
check("wrap: wide characters count two cells", ui::wrap("界界界界界", 6).len() == 2)

// ---- incremental rendering ----
ui::load(sample_tree())
lt first_frame = ui::render(20, 12)
check("render: first frame draws", first_frame.len() > 500)
check("render: unchanged interface emits nothing", ui::render(20, 12) == "")
ui::set_text("title", "Changed")
lt small = ui::render(20, 12)
check("render: one label change is a small update", small.len() > 0 && small.len() < 120)
ui::set_text("inside", "inner")
check("render: change inside a box stays local", ui::render(20, 12).len() < 120)
check("render: resize repaints everything", ui::render(30, 14).len() > 500)

// ---- focus and keys ----
ui::load(ui::column([
    ui::id(ui::button("One"), "one"),
    ui::id(ui::input("name"), "name"),
    ui::id(ui::checkbox("Flag"), "flag"),
    ui::id(ui::list(["x", "y", "z"]), "items")
]))
ui::layout(30, 10)
check("focus: starts on the first focusable", ui::focused_id() == "one")
ui::handle_key(9, "")
check("focus: Tab moves forward", ui::focused_id() == "name")
ui::handle_key(1010, "")
check("focus: Shift+Tab moves back", ui::focused_id() == "one")
ui::handle_key(1010, "")
check("focus: Shift+Tab wraps", ui::focused_id() == "items")
ui::focus_id("one")
ui::handle_key(13, "")
lt pressed = ui::next_event()
check("button: Enter produces an action", pressed[0] == "action" && pressed[4] == "one")
check("event queue empties", !ui::has_event())

// ---- text input, including editing in the middle (regression) ----
ui::focus_id("name")
ui::handle_key(104, "h")
ui::handle_key(105, "i")
ui::handle_key(33, "!")
check("input: typing appends", ui::text_of("name") == "hi!")
ui::handle_key(1004, "")
ui::handle_key(1004, "")
ui::handle_key(120, "x")
check("input: insert in the middle keeps the tail", ui::text_of("name") == "hxi!")
ui::handle_key(127, "")
check("input: backspace in the middle keeps the tail", ui::text_of("name") == "hi!")
ui::handle_key(1007, "")
check("input: delete removes the next character", ui::text_of("name") == "h!")
ui::handle_key(233, "é")
check("input: multibyte text", ui::text_of("name") == "hé!")
ui::handle_key(127, "")
check("input: backspace removes a whole multibyte character", ui::text_of("name") == "h!")
ui::handle_key(21, "")
check("input: Ctrl+U clears before the cursor", ui::text_of("name") == "!")
ui::handle_key(13, "")
lt submitted = ui::next_event()
check("input: Enter submits", submitted[0] == "action" && submitted[4] == "name" && submitted[1] == 13)
ui::set_text("name", "reset")
check("input: set_text replaces the value", ui::text_of("name") == "reset")

// ---- checkbox ----
ui::focus_id("flag")
ui::handle_key(32, " ")
lt toggled = ui::next_event()
check("checkbox: Space toggles and reports a change", ui::checked("flag") && toggled[0] == "change" && toggled[1] == 1)
ui::set_checked("flag", false)
check("checkbox: set_checked", !ui::checked("flag"))

// ---- list ----
ui::focus_id("items")
ui::handle_key(1002, "")
lt moved = ui::next_event()
check("list: Down selects the next row", ui::selected("items") == 1 && moved[0] == "change")
ui::handle_key(1006, "")
check("list: End selects the last row", ui::selected_text("items") == "z")
ui::handle_key(1002, "")
check("list: selection stops at the end", ui::selected("items") == 2)
ui::set_items("items", ["a", "b"])
check("list: set_items clamps the selection", ui::selected("items") == 1 && ui::item_count("items") == 2)
check("list: item_at", ui::item_at("items", 0) == "a")

// ---- tabs ----
ui::load(ui::id(ui::tabs(["One", "Two"], [
    ui::column([ui::id(ui::button("p1"), "p1")]),
    ui::column([ui::id(ui::button("p2"), "p2"), ui::id(ui::input("x"), "p2input")])
]), "tabs"))
ui::layout(30, 6)
check("tabs: starts on the tab header", ui::focused_id() == "tabs")
ui::handle_key(1003, "")
check("tabs: Right switches page", ui::selected("tabs") == 1)
lt tab_change = ui::next_event()
check("tabs: switching reports a change", tab_change[0] == "change" && tab_change[1] == 1)
ui::handle_key(9, "")
check("tabs: focus follows the visible page", ui::focused_id() == "p2")

// ---- mouse ----
ui::load(ui::column([
    ui::id(ui::button("Left"), "left"),
    ui::id(ui::list(["a", "b", "c"]), "rows")
]))
ui::layout(20, 6)
ui::handle_mouse(0, 2, 0, "press")
lt clicked = ui::next_event()
check("mouse: clicking a button focuses it and acts", ui::focused_id() == "left" && clicked[0] == "action")
ui::handle_mouse(0, 3, 2, "press")
check("mouse: clicking a list row selects it", ui::selected("rows") == 1 && ui::focused_id() == "rows")
ui::handle_mouse(65, 3, 2, "wheel")
check("mouse: wheel moves the selection", ui::selected("rows") == 2)
ui::handle_mouse(0, 19, 5, "press")
check("mouse: clicking empty space is harmless", ui::focused_id() == "rows")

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
