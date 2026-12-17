import .src.ui.engine as engine
import .src.ui.markdown as md
import .src.ui.onglet as onglet
import .src.net.json as json
import .src.net.http as http
import .src.core.style as palette

// Markdown, JSON, HTTP helpers, colours, tabs variants, widget classes and validation.
// Everything here runs offline.
muts failures = [0]

fn check(name: string, ok: bool) {
    if (ok) { print("OK " + name + "\n") }
    else {
        print("FAIL " + name + "\n")
        failures[0] = failures[0] + 1
    }
}

fn has_line(lines: array, wanted: string): bool {
    muts k = 0
    while (k < lines.len()) {
        if (md::plain(lines[k]) == wanted) { ret true }
        k = k + 1
    }
    ret false
}

fn any_line_has(lines: array, part: string): bool {
    muts k = 0
    while (k < lines.len()) {
        if (gs_string_contains(md::plain(lines[k]), part) == 1) { ret true }
        k = k + 1
    }
    ret false
}

// ---- markdown ----
lt doc = "# Titre\n\nUn *mot* **gras** `code` [lien](http://x) et snake_case_name.\n\n- un\n  - deux\n- [x] fait\n- [ ] reste\n1. premier\n\n> citation\n\n```\nlt a = 1\n```\n\n| A | B |\n|---|---|\n| 1 | 22 |\n\n---\n\n![logo](http://img) <br> fin"
lt out = md::render(doc, 40)
check("markdown: heading with a double rule", has_line(out, "Titre") && has_line(out, "════════════════════════════════════════"))
check("markdown: inline markup is removed", any_line_has(md::render(doc, 80), "Un mot gras code lien et snake_case_name."))
check("markdown: bullets and nesting", has_line(out, "• un") && has_line(out, "  ◦ deux"))
check("markdown: task list", has_line(out, "☑ fait") && has_line(out, "☐ reste"))
check("markdown: ordered list", has_line(out, "1. premier"))
check("markdown: quote", has_line(out, "▎ citation"))
check("markdown: fenced code", has_line(out, "│ lt a = 1"))
check("markdown: table", has_line(out, "│ A │ B  │") && has_line(out, "│ 1 │ 22 │"))
check("markdown: rule", has_line(out, "────────────────────────────────────────"))
check("markdown: images and html become text", any_line_has(out, "[logo] fin"))
lt narrow = md::render("Un paragraphe assez long pour devoir passer à la ligne plusieurs fois", 20)
check("markdown: paragraphs wrap to the width", narrow.len() >= 4 && engine::text_width(md::plain(narrow[0])) <= 20)
check("markdown: empty input renders nothing", md::render("", 30).len() == 0)
lt wide = md::render("| nom | valeur |\n|---|---|\n| une cellule vraiment très longue | autre cellule très longue |", 24)
check("markdown: wide tables are squeezed to fit", engine::text_width(md::plain(wide[1])) <= 24)

// ---- markdown widget ----
muts long_doc = ""
muts n = 0
while (n < 40) {
    long_doc = long_doc + "ligne " + n + "\n\n"
    n = n + 1
}
engine::load(engine::column([engine::id(engine::markdown(long_doc), "doc")]))
engine::layout(30, 6)
check("markdown widget: focusable", engine::focused_id() == "doc")
check("markdown widget: first render draws", engine::render(30, 6).len() > 100)
check("markdown widget: idle frame is empty", engine::render(30, 6) == "")
engine::handle_key(1002, "")
engine::render(30, 6)
check("markdown widget: Down scrolls one line", engine::selected("doc") == 1)
engine::handle_key(1009, "")
engine::render(30, 6)
check("markdown widget: PageDown scrolls a page", engine::selected("doc") == 6)
engine::handle_mouse(65, 3, 2, "wheel")
check("markdown widget: wheel scrolls three lines", engine::selected("doc") == 9)
engine::handle_key(1006, "")
engine::render(30, 6)
check("markdown widget: End reaches the bottom", engine::selected("doc") > 60)
engine::handle_key(1005, "")
check("markdown widget: Home goes back to the top", engine::selected("doc") == 0)
engine::set_text("doc", "# Nouveau")
check("markdown widget: set_text replaces the document", engine::render(30, 6).len() > 20 && engine::text_of("doc") == "# Nouveau")
engine::render(40, 8)
check("markdown widget: resize renders again", engine::render(30, 6).len() > 20)

// ---- json ----
lt sample = "{\"name\":\"curse\",\"n\":5,\"ok\":true,\"none\":null,\"owner\":{\"login\":\"gopu-inc\"},\"tags\":[\"a\",\"b\"],\"items\":[{\"t\":\"x\"},{\"t\":\"y\\n2\"},{\"t\":\"\\u00e9\\u4e16 \\ud83d\\ude00\"}],\"empty\":[]}"
check("json: parses a document", json::parse(sample))
check("json: scalars and nested paths", json::get("name") == "curse" && json::get("owner.login") == "gopu-inc" && json::get_int("n") == 5 && json::get_bool("ok"))
check("json: types", json::type_of("tags") == "array" && json::type_of("owner") == "object" && json::type_of("none") == "null" && json::type_of("zz") == "")
check("json: count and keys", json::count("items") == 3 && json::count("empty") == 0 && json::keys("owner")[0] == "login")
lt ts = json::values("items", "t")
check("json: values of an array of objects", ts.len() == 3 && ts[0] == "x" && ts[1] == "y\n2")
check("json: unicode escapes and surrogate pairs", ts[2] == "é世 😀")
check("json: array root and missing paths", json::parse("[1, 2.5, \"z\"]") && json::get("1") == "2.5" && json::get_or("9", "d") == "d")
check("json: invalid documents are refused", !json::parse("{\"a\":") && json::last_error() != "" && !json::parse("[1,2") && !json::parse("{} x"))
check("json: quote escapes", json::quote("a\"b\n") == "\"a\\\"b\\n\"")

// ---- http helpers (no network) ----
check("http: url encoding", http::encode("a b&c=é/x~") == "a%20b%26c%3D%C3%A9%2Fx~")

// ---- colours ----
check("colors: hex forms", palette::hex("#ff8800") == palette::rgb(255, 136, 0) && palette::hex("f80") == palette::rgb(255, 136, 0) && palette::hex("zz") == -1)
check("colors: names", palette::named("Red") == 1 && palette::named("ORANGE") == palette::rgb(255, 140, 0) && palette::named("#00ff00") == palette::rgb(0, 255, 0) && palette::named("nope") == -1)
lt halfway = palette::mix(palette::rgb(0, 0, 0), palette::rgb(200, 100, 50), 50)
check("colors: mix", palette::red_of(halfway) == 100 && palette::green_of(halfway) == 50 && palette::blue_of(halfway) == 25)
check("colors: lighten, darken, contrast", palette::red_of(palette::lighten(palette::rgb(0, 0, 0), 100)) == 255 && palette::red_of(palette::darken(palette::rgb(200, 0, 0), 100)) == 0 && palette::contrast(palette::rgb(250, 250, 250)) == palette::rgb(0, 0, 0) && palette::contrast(0) == palette::rgb(255, 255, 255))
check("colors: ANSI and cube colours convert to rgb", palette::red_of(1) == 128 && palette::red_of(196) == 255 && palette::blue_of(240) == 88)
palette::define_theme("custom", 1, 2, 3, 4, 5, 6, 7, 8)
check("colors: custom themes", palette::use_theme("custom") && palette::theme_color(0) == 1 && palette::theme_color(7) == 8)
check("colors: built-in themes", palette::use_theme("dracula") && palette::use_theme("nord") && palette::use_theme("gruvbox") && palette::use_theme("solarized") && palette::use_theme("github"))
palette::use_theme("dark")
check("colors: theme list includes custom ones", palette::theme_names().len() == 11)
engine::load(engine::column([engine::gradient(engine::progress(100), palette::rgb(0, 255, 0), palette::rgb(255, 0, 0))]))
check("colors: gradient progress bars use 24-bit colours", gs_string_contains(engine::render(40, 6), "38;2;") == 1)

// ---- classification and validation ----
check("classes: every kind has one class", engine::class_of("column") == "container" && engine::class_of("button") == "control" && engine::class_of("label") == "display" && engine::class_of("markdown") == "control" && engine::class_of("nope") == "unknown")
muts classified = 0
lt groups = ["container", "control", "display"]
muts g = 0
while (g < 3) {
    classified = classified + engine::kinds_of(groups[g]).len()
    g = g + 1
}
check("classes: kinds_of lists every widget", classified == 15)
engine::load(engine::column([engine::id(engine::label("a"), "dup"), engine::id(engine::label("b"), "dup"), ["bogus", "x"]]))
lt found = engine::problems()
check("validation: duplicate ids and unknown kinds are reported", found.len() == 2)
engine::load(engine::column([engine::id(engine::label("a"), "one")]))
check("validation: a clean tree has no problem", engine::problems().len() == 0)

// ---- tabs variants and onglet ----
muts variant = 0
while (variant < 5) {
    engine::load(engine::id(engine::variant(engine::tabs(["Un", "Deux", "Trois"], [engine::label("p1"), engine::label("p2"), engine::label("p3")]), variant), "t"))
    lt frame = engine::render(40, 6)
    check("tabs variant " + variant + " renders its titles", frame.len() > 100 && gs_string_contains(frame, "Deux") == 1)
    variant = variant + 1
}
engine::load(engine::id(onglet::lateral(["Fichiers", "Git"], [engine::label("explorateur"), engine::label("historique")]), "side"))
engine::render(40, 6)
engine::handle_key(1002, "")
check("onglet: sidebar uses Up/Down", onglet::actif("side") == 1)
engine::handle_key(1001, "")
check("onglet: sidebar Up goes back", onglet::actif("side") == 0)
engine::handle_mouse(0, 2, 1, "press")
check("onglet: clicking a sidebar title selects it", onglet::actif("side") == 1)
onglet::badge("side", 1, "Git", 12)
check("onglet: badge shows a count", engine::item_at("side", 1) == "Git (12)")
onglet::badge("side", 1, "Git", 0)
check("onglet: badge without count", engine::item_at("side", 1) == "Git")
engine::load(onglet::assistant("wiz", ["A", "B", "C"], [engine::label("a"), engine::label("b"), engine::label("c")]))
engine::render(40, 6)
onglet::rafraichir("wiz")
check("onglet: wizard starts on step 1", onglet::actif("wiz") == 0 && engine::text_of("wiz_prev") == "—")
muts step = 0
while (step < 2) {
    onglet::suivre(["action", 0, 0, 0, "wiz_next"], "wiz")
    step = step + 1
}
onglet::rafraichir("wiz")
check("onglet: wizard reaches the last step", onglet::actif("wiz") == 2 && engine::text_of("wiz_next") == "Terminer ✓")
check("onglet: not finished before the last press", !onglet::termine(["action", 0, 0, 0, "wiz_next"], "wiz"))
onglet::suivre(["action", 0, 0, 0, "wiz_next"], "wiz")
check("onglet: finished after pressing Terminer", onglet::termine(["action", 0, 0, 0, "wiz_next"], "wiz") && !onglet::termine(["action", 0, 0, 0, "wiz_next"], "wiz"))
check("onglet: previous goes back", onglet::suivre(["action", 0, 0, 0, "wiz_prev"], "wiz") && onglet::actif("wiz") == 1)

// ---- stability ----
engine::load(engine::column([engine::id(engine::label("ok"), "x")]))
check("stability: small terminals get a message", gs_string_contains(engine::render(19, 6), "Terminal trop petit") == 1)
check("stability: the same small size does not repaint", engine::render(19, 6) == "")
check("stability: growing back repaints the interface", engine::render(40, 10).len() > 20)
engine::load(engine::column([engine::id(engine::list(["a", "b", "c"]), "pool")]))
muts round = 0
while (round < 60) {
    muts replacement = []
    muts m = 0
    while (m < 5 + round % 7) {
        replacement = replacement.push("item " + round + "." + m)
        m = m + 1
    }
    engine::set_items("pool", replacement)
    round = round + 1
}
check("stability: items survive many replacements (pool compaction)", engine::item_count("pool") == 5 + 59 % 7 && engine::item_at("pool", 0) == "item 59.0")
check("stability: unknown ids are ignored", engine::find("missing") == -1 && engine::text_of("missing") == "" && !engine::focus_id("missing"))

if (failures[0] > 0) {
    print("" + failures[0] + " check(s) failed\n")
    exit(1)
}
print("all content checks passed\n")
