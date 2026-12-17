// Curse UI engine.
//
// Widgets are described with plain nested arrays (see the constructors below),
// compiled once by load() into a flat "arena" of parallel arrays, and then
// addressed by id. Keeping the live state in flat module-level arrays is what
// makes this engine fast and correct in Goscript: arrays are copied by value,
// so state kept inside a nested tree could never be updated through variables,
// and nested-array access costs O(size). See docs/PERFORMANCE.md.
//
// Naming rule for this file: parameters start with p_, and no local variable
// may share the name of a function or import alias of the module (Goscript
// does not scope those names properly), hence the odd local names below.

import ..core.terminal as terminal
import ..core.text as screen
import ..core.style as palette
import .markdown as mdrender

// ---- Widget description -------------------------------------------------
// Every constructor returns a 14-slot array:
//  0 kind  1 text  2 hint  3 a  4 b  5 flag  6 id  7 children
//  8 fg  9 bg  10 attributes  11 size mode  12 size  13 items

fn make_widget(p_kind: string, p_text: string, p_hint: string, p_a: int, p_b: int,
               p_flag: int, p_children: array, p_items: array): array {
    ret [p_kind, p_text, p_hint, p_a, p_b, p_flag, "", p_children, -2, -2, -1, 0, 0, p_items]
}

pub fn label(p_text: string): array { ret make_widget("label", p_text, "", 0, 0, 0, [], []) }
pub fn paragraph(p_text: string): array { ret make_widget("paragraph", p_text, "", 0, 0, 0, [], []) }
pub fn button(p_text: string): array { ret make_widget("button", p_text, "", 0, 0, 0, [], []) }
pub fn input(p_hint: string): array { ret make_widget("input", "", p_hint, 0, 0, 0, [], []) }
pub fn checkbox(p_text: string): array { ret make_widget("checkbox", p_text, "", 0, 0, 0, [], []) }
pub fn progress(p_percent: int): array { ret make_widget("progress", "", "", p_percent, 0, 0, [], []) }
pub fn separator(): array { ret make_widget("separator", "", "", 0, 0, 0, [], []) }
pub fn spacer(): array { ret make_widget("spacer", "", "", 0, 0, 0, [], []) }
pub fn list(p_items: array): array { ret make_widget("list", "", "", 0, 0, 0, [], p_items) }
pub fn column(p_children: array): array { ret make_widget("column", "", "", 0, 0, 0, p_children, []) }
pub fn row(p_children: array): array { ret make_widget("row", "", "", 0, 0, 0, p_children, []) }
// Scrollable Markdown viewer (see markdown.gjs for the supported syntax).
pub fn markdown(p_text: string): array { ret make_widget("markdown", p_text, "", 0, 0, 0, [], []) }
pub fn tabs(p_titles: array, p_pages: array): array {
    ret make_widget("tabs", "", "", 0, 0, 0, p_pages, p_titles)
}
// A bordered panel with a title around one child (use column([...]) for several).
pub fn box(p_title: string, p_child: array): array {
    ret make_widget("box", p_title, "", 0, 0, 0, [p_child], [])
}
// Empty space of n cells around one child.
pub fn pad(p_amount: int, p_child: array): array {
    ret make_widget("pad", "", "", p_amount, 0, 0, [p_child], [])
}
// A vertical line, meant for rows: 1 cell wide.
pub fn vseparator(): array {
    muts made = make_widget("separator", "", "", 0, 0, 1, [], [])
    made[11] = 1
    made[12] = 1
    ret made
}

pub fn id(p_widget: array, p_id: string): array {
    muts made = p_widget
    made[6] = p_id
    ret made
}
// Colors and attributes for one widget; pass -2 to keep the theme value.
pub fn with_style(p_widget: array, p_fg: int, p_bg: int, p_attributes: int): array {
    muts made = p_widget
    made[8] = p_fg
    made[9] = p_bg
    made[10] = p_attributes
    ret made
}
pub fn fixed(p_widget: array, p_size: int): array {
    muts made = p_widget
    made[11] = 1
    made[12] = p_size
    ret made
}
pub fn flex(p_widget: array, p_weight: int): array {
    muts made = p_widget
    made[11] = 2
    made[12] = p_weight
    ret made
}
// Text alignment for labels and paragraphs: 0 left, 1 center, 2 right.
pub fn align(p_widget: array, p_mode: int): array {
    muts made = p_widget
    made[5] = p_mode
    ret made
}
// Border for boxes: 0 rounded, 1 single, 2 double, 3 heavy.
pub fn border(p_widget: array, p_mode: int): array {
    muts made = p_widget
    made[5] = p_mode
    ret made
}
// Look of a tabs widget: 0 classic, 1 boxed, 2 pills, 3 sidebar (titles on the left), 4 steps.
pub fn variant(p_widget: array, p_mode: int): array {
    muts made = p_widget
    made[5] = p_mode
    ret made
}
// Colour gradient for a progress bar, from p_from (empty end) to p_to (full end).
pub fn gradient(p_widget: array, p_from: int, p_to: int): array {
    muts made = p_widget
    made[5] = 1
    made[8] = p_from
    made[9] = p_to
    ret made
}
pub fn checked_by_default(p_widget: array, p_checked: bool): array {
    muts made = p_widget
    if (p_checked) { made[3] = 1 } else { made[3] = 0 }
    ret made
}
pub fn with_value(p_widget: array, p_value: string): array {
    muts made = p_widget
    made[1] = p_value
    made[3] = p_value.len()
    ret made
}

// ---- Arena ----------------------------------------------------------------

muts n_kind = []
muts n_id = []
muts n_text = []
muts n_hint = []
muts n_parent = []
muts n_first = []
muts n_next = []
muts n_nchild = []
muts n_a = []
muts n_b = []
muts n_flag = []
muts n_fg = []
muts n_bg = []
muts n_attr = []
muts n_mode = []
muts n_size = []
muts n_x = []
muts n_y = []
muts n_w = []
muts n_h = []
muts n_sig = []
muts n_wrap_sig = []
muts n_wrap_count = []
muts n_item_start = []
muts n_item_count = []
muts item_pool = []

muts node_count = 0
muts root_node = -1
muts focus_node = -1
muts epoch = 1
muts screen_w = 0
muts screen_h = 0
muts dirty = true
muts force_clear = true

// Problems found while compiling the tree (unknown kinds, duplicate ids).
muts problem_list = []
muts minimum_w = 20
muts minimum_h = 5
muts was_too_small = false

muts out_kind = []
muts out_arg = []
muts out_id = []
muts out_head = 0

fn num(p_value: int): string { ret "" + p_value }

fn reset_arena() {
    n_kind = []
    n_id = []
    n_text = []
    n_hint = []
    n_parent = []
    n_first = []
    n_next = []
    n_nchild = []
    n_a = []
    n_b = []
    n_flag = []
    n_fg = []
    n_bg = []
    n_attr = []
    n_mode = []
    n_size = []
    n_x = []
    n_y = []
    n_w = []
    n_h = []
    n_sig = []
    n_wrap_sig = []
    n_wrap_count = []
    n_item_start = []
    n_item_count = []
    item_pool = []
    node_count = 0
    root_node = -1
    focus_node = -1
    out_kind = []
    out_arg = []
    out_id = []
    out_head = 0
    problem_list = []
}

// Item storage is append-only; when the pool is mostly dead ranges (lists replaced many
// times, markdown re-rendered on resize), rebuild it from the live ranges.
fn compact_pool() {
    muts live = 0
    muts k = 0
    while (k < node_count) {
        live = live + n_item_count[k]
        k = k + 1
    }
    if (item_pool.len() <= 3 * live + 1000) { ret }
    muts fresh = []
    muts node_at = 0
    while (node_at < node_count) {
        lt old_start = n_item_start[node_at]
        lt old_count = n_item_count[node_at]
        n_item_start[node_at] = fresh.len()
        muts j = 0
        while (j < old_count) {
            fresh = fresh.push(item_pool[old_start + j])
            j = j + 1
        }
        node_at = node_at + 1
    }
    item_pool = fresh
}

fn store_items(p_node: int, p_items: array) {
    lt count = p_items.len()
    if (count == n_item_count[p_node]) {
        muts k = 0
        while (k < count) {
            item_pool[n_item_start[p_node] + k] = p_items[k]
            k = k + 1
        }
        ret
    }
    if (item_pool.len() > 4000) { compact_pool() }
    n_item_start[p_node] = item_pool.len()
    n_item_count[p_node] = count
    muts k2 = 0
    while (k2 < count) {
        item_pool = item_pool.push(p_items[k2])
        k2 = k2 + 1
    }
}

fn add_node(p_parent: int, p_widget: array): int {
    lt index = node_count
    node_count = node_count + 1
    lt kind_name = p_widget[0]
    muts caption = ""
    muts hint_text = ""
    muts slot_a = 0
    muts slot_b = 0
    muts slot_flag = 0
    muts widget_id = ""
    muts kids = []
    muts items_in = []
    muts fg_in = -2
    muts bg_in = -2
    muts attr_in = -1
    muts mode_in = 0
    muts size_in = 0
    lt slots = p_widget.len()
    if (slots >= 14) {
        caption = p_widget[1]
        hint_text = p_widget[2]
        slot_a = p_widget[3]
        slot_b = p_widget[4]
        slot_flag = p_widget[5]
        widget_id = p_widget[6]
        kids = p_widget[7]
        fg_in = p_widget[8]
        bg_in = p_widget[9]
        attr_in = p_widget[10]
        mode_in = p_widget[11]
        size_in = p_widget[12]
        items_in = p_widget[13]
    } else {
        // Arrays built by the older widgets:: constructors.
        if (kind_name == "column" || kind_name == "row") { kids = p_widget[1] }
        else if (kind_name == "input") { hint_text = p_widget[2] }
        else { caption = p_widget[1] }
    }
    if (class_of(kind_name) == "unknown") {
        problem_list = problem_list.push("unknown widget kind '" + kind_name + "'")
    }
    if (widget_id != "" && id_taken(widget_id, index)) {
        problem_list = problem_list.push("duplicate id '" + widget_id + "'")
    }
    n_kind = n_kind.push(kind_name)
    n_id = n_id.push(widget_id)
    n_text = n_text.push(caption)
    n_hint = n_hint.push(hint_text)
    n_parent = n_parent.push(p_parent)
    n_first = n_first.push(-1)
    n_next = n_next.push(-1)
    n_nchild = n_nchild.push(0)
    n_a = n_a.push(slot_a)
    n_b = n_b.push(slot_b)
    n_flag = n_flag.push(slot_flag)
    n_fg = n_fg.push(fg_in)
    n_bg = n_bg.push(bg_in)
    n_attr = n_attr.push(attr_in)
    n_mode = n_mode.push(mode_in)
    n_size = n_size.push(size_in)
    n_x = n_x.push(0)
    n_y = n_y.push(0)
    n_w = n_w.push(0)
    n_h = n_h.push(0)
    n_sig = n_sig.push("")
    n_wrap_sig = n_wrap_sig.push("")
    n_wrap_count = n_wrap_count.push(0)
    n_item_start = n_item_start.push(0)
    n_item_count = n_item_count.push(0)
    store_items(index, items_in)
    muts previous = -1
    muts c = 0
    lt kid_count = kids.len()
    while (c < kid_count) {
        lt child_index = add_node(index, kids[c])
        if (previous >= 0) { n_next[previous] = child_index }
        else { n_first[index] = child_index }
        previous = child_index
        n_nchild[index] = n_nchild[index] + 1
        c = c + 1
    }
    ret index
}

// Compiles a widget tree. Call it again to replace the whole interface.
pub fn load(p_root: array) {
    reset_arena()
    root_node = add_node(-1, p_root)
    dirty = true
    force_clear = true
    epoch = epoch + 1
    focus_first()
}

pub fn node_total(): int { ret node_count }

// What is wrong with the loaded tree; an empty array means it is valid.
pub fn problems(): array { ret problem_list }

fn id_taken(p_id: string, p_limit: int): bool {
    muts k = 0
    while (k < p_limit) {
        if (n_id[k] == p_id) { ret true }
        k = k + 1
    }
    ret false
}

pub fn find(p_id: string): int {
    if (p_id == "") { ret -1 }
    muts k = 0
    while (k < node_count) {
        if (n_id[k] == p_id) { ret k }
        k = k + 1
    }
    ret -1
}

// Every widget belongs to one class:
//   container  holds other widgets and lays them out   column row box pad tabs
//   control    takes the focus and reacts to input    button input checkbox list markdown
//   display    only shows something                    label paragraph progress separator spacer
// (tabs is a container whose header is also focusable.) Anything else is "unknown".
pub fn class_of(p_kind: string): string {
    if (p_kind == "column" || p_kind == "row" || p_kind == "box" || p_kind == "pad" || p_kind == "tabs") { ret "container" }
    if (p_kind == "button" || p_kind == "input" || p_kind == "checkbox" || p_kind == "list" || p_kind == "markdown") { ret "control" }
    if (p_kind == "label" || p_kind == "paragraph" || p_kind == "progress" || p_kind == "separator" || p_kind == "spacer") { ret "display" }
    ret "unknown"
}

// All widget kinds of a class, for documentation and tests.
pub fn kinds_of(p_class: string): array {
    if (p_class == "container") { ret ["column", "row", "box", "pad", "tabs"] }
    if (p_class == "control") { ret ["button", "input", "checkbox", "list", "markdown"] }
    if (p_class == "display") { ret ["label", "paragraph", "progress", "separator", "spacer"] }
    ret []
}

fn is_container(p_kind: string): bool { ret class_of(p_kind) == "container" }

fn is_focusable(p_kind: string): bool {
    ret class_of(p_kind) == "control" || p_kind == "tabs"
}

// Tabs only show their active page; every other container shows all children.
fn is_shown_child(p_parent: int, p_position: int): bool {
    if (n_kind[p_parent] == "tabs") { ret p_position == n_a[p_parent] }
    ret true
}

// ---- Text helpers ---------------------------------------------------------

fn spaces(p_count: int): string {
    if (p_count <= 0) { ret "" }
    ret gpm_tui_repeat(" ", p_count)
}

fn repeat_glyph(p_glyph: string, p_count: int): string {
    if (p_count <= 0) { ret "" }
    ret gpm_tui_repeat(p_glyph, p_count)
}

// Bytes [p_from, p_to) of a string.
fn slice_bytes(p_source: string, p_from: int, p_to: int): string {
    if (p_to <= p_from) { ret "" }
    ret gs_string_slice(p_source, num(p_from + 1), num(p_to))
}

// gs_string_slice treats an empty end as 0 (empty result), so pass the length.
fn tail_bytes(p_source: string, p_from: int): string {
    ret gs_string_slice(p_source, num(p_from + 1), num(p_source.len()))
}

// Display width of a whole string, in terminal cells.
pub fn text_width(p_source: string): int {
    lt measured = screen::fit_text(p_source, 100000)
    ret measured[1]
}

fn goto(p_x: int, p_y: int): string {
    ret "\033[" + num(p_y + 1) + ";" + num(p_x + 1) + "H"
}

// Greedy word wrap into lines of at most p_width cells. "\n" forces a break.
pub fn wrap(p_source: string, p_width: int): array {
    muts lines = []
    if (p_width < 1) { ret lines }
    lt total = p_source.len()
    muts line = ""
    muts line_width = 0
    muts word_start = 0
    muts index = 0
    muts finished = false
    muts word = ""
    muts word_cells = 0
    muts guard = 0
    muts cut = []
    muts piece = ""
    while (!finished) {
        muts at_end = index >= total
        muts at_break = false
        muts at_space = false
        if (!at_end) {
            if (p_source[index] == "\n") { at_break = true }
            if (p_source[index] == " ") { at_space = true }
        }
        if (at_end || at_break || at_space) {
            word = slice_bytes(p_source, word_start, index)
            word_cells = text_width(word)
            guard = 0
            while (word_cells > p_width && guard < 500) {
                // A word longer than the line is cut to fit.
                if (line_width > 0) {
                    lines = lines.push(line)
                    line = ""
                    line_width = 0
                }
                cut = screen::fit_text(word, p_width)
                piece = cut[0]
                if (piece.len() < 1) { guard = 500 }
                lines = lines.push(piece)
                word = tail_bytes(word, piece.len())
                word_cells = text_width(word)
                guard = guard + 1
            }
            if (word_cells > 0) {
                if (line_width == 0) {
                    line = word
                    line_width = word_cells
                } else if (line_width + 1 + word_cells <= p_width) {
                    line = line + " " + word
                    line_width = line_width + 1 + word_cells
                } else {
                    lines = lines.push(line)
                    line = word
                    line_width = word_cells
                }
            }
            word_start = index + 1
            if (at_break) {
                lines = lines.push(line)
                line = ""
                line_width = 0
            }
            if (at_end) { finished = true }
        }
        index = index + 1
    }
    if (line_width > 0) { lines = lines.push(line) }
    ret lines
}

fn paragraph_height(p_node: int, p_width: int): int {
    lt key = num(p_width) + ":" + n_text[p_node]
    if (n_wrap_sig[p_node] != key) {
        lt wrapped = wrap(n_text[p_node], p_width)
        n_wrap_sig[p_node] = key
        n_wrap_count[p_node] = wrapped.len()
    }
    if (n_wrap_count[p_node] < 1) { ret 1 }
    ret n_wrap_count[p_node]
}

// ---- Tabs helpers ---------------------------------------------------------------

fn tab_title(p_node: int, p_index: int): string {
    ret item_pool[n_item_start[p_node] + p_index]
}

// Steps (variant 4) are numbered; other variants show the title as is.
fn tab_label(p_node: int, p_index: int): string {
    if (n_flag[p_node] == 4) { ret num(p_index + 1) + " " + tab_title(p_node, p_index) }
    ret tab_title(p_node, p_index)
}

// Width of the title column of a sidebar (variant 3), between 10 and a third of the width.
fn sidebar_width(p_node: int, p_total: int): int {
    muts widest = 0
    muts t = 0
    lt total = n_item_count[p_node]
    while (t < total) {
        lt cells = text_width(tab_title(p_node, t)) + 4
        if (cells > widest) { widest = cells }
        t = t + 1
    }
    lt cap = p_total / 3
    if (widest > cap) { widest = cap }
    if (widest < 10) { widest = 10 }
    if (widest > p_total - 2) { widest = p_total - 2 }
    if (widest < 1) { widest = 1 }
    ret widest
}

// ---- Markdown --------------------------------------------------------------------

// Renders the source for this width and theme (cached) into the item pool.
fn ensure_markdown(p_node: int, p_width: int) {
    muts content_w = p_width - 1
    if (content_w < 8) { content_w = 8 }
    lt key = num(content_w) + ":" + palette::current_theme() + ":" + num(n_flag[p_node]) + ":" + num(n_text[p_node].len())
    if (n_wrap_sig[p_node] == key) { ret }
    n_wrap_sig[p_node] = key
    store_items(p_node, mdrender::render(n_text[p_node], content_w))
}

// ---- Layout ---------------------------------------------------------------

fn natural_height(p_node: int, p_width: int): int {
    lt kind_name = n_kind[p_node]
    if (kind_name == "paragraph") { ret paragraph_height(p_node, p_width) }
    if (kind_name == "list") {
        muts shown = n_item_count[p_node]
        if (shown > 6) { shown = 6 }
        if (shown < 1) { shown = 1 }
        ret shown
    }
    if (kind_name == "markdown") {
        ensure_markdown(p_node, p_width)
        if (n_item_count[p_node] < 1) { ret 1 }
        ret n_item_count[p_node]
    }
    if (kind_name == "column") { ret stack_height(p_node, p_width) }
    if (kind_name == "row") {
        muts tallest = 1
        muts c = n_first[p_node]
        while (c >= 0) {
            lt h_child = child_height(c, p_width)
            if (h_child > tallest) { tallest = h_child }
            c = n_next[c]
        }
        ret tallest
    }
    if (kind_name == "box") { ret 2 + stack_height(p_node, p_width - 2) }
    if (kind_name == "pad") { ret 2 * n_a[p_node] + stack_height(p_node, p_width - 2 * n_a[p_node]) }
    if (kind_name == "tabs") {
        muts page_height = 1
        muts pos = 0
        muts c2 = n_first[p_node]
        while (c2 >= 0) {
            if (pos == n_a[p_node]) { page_height = child_height(c2, p_width) }
            pos = pos + 1
            c2 = n_next[c2]
        }
        if (n_flag[p_node] == 3) {
            if (n_item_count[p_node] > page_height) { ret n_item_count[p_node] }
            ret page_height
        }
        ret 1 + page_height
    }
    ret 1
}

// Height a child asks for; fixed() sets the width instead inside a row.
fn child_height(p_node: int, p_width: int): int {
    if (n_mode[p_node] == 1 && n_kind[n_parent[p_node]] != "row") { ret n_size[p_node] }
    ret natural_height(p_node, p_width)
}

fn stack_height(p_node: int, p_width: int): int {
    muts total = 0
    muts c = n_first[p_node]
    muts pos = 0
    while (c >= 0) {
        if (is_shown_child(p_node, pos)) { total = total + child_height(c, p_width) }
        pos = pos + 1
        c = n_next[c]
    }
    ret total
}

fn set_rect(p_node: int, p_x: int, p_y: int, p_w: int, p_h: int) {
    muts w_fixed = p_w
    muts h_fixed = p_h
    if (w_fixed < 0) { w_fixed = 0 }
    if (h_fixed < 0) { h_fixed = 0 }
    n_x[p_node] = p_x
    n_y[p_node] = p_y
    n_w[p_node] = w_fixed
    n_h[p_node] = h_fixed
}

fn hide_subtree(p_node: int) {
    n_w[p_node] = 0
    n_h[p_node] = 0
    muts c = n_first[p_node]
    while (c >= 0) {
        hide_subtree(c)
        c = n_next[c]
    }
}

// Splits the main axis between children: fixed sizes first, then flex weights.
// Rows give every auto child an equal share; columns give auto children their
// natural height.
fn layout_stack(p_node: int, p_x: int, p_y: int, p_w: int, p_h: int, p_vertical: bool) {
    muts used = 0
    muts weights = 0
    muts c = n_first[p_node]
    muts pos = 0
    while (c >= 0) {
        if (is_shown_child(p_node, pos)) {
            lt mode_of = n_mode[c]
            if (mode_of == 1) {
                if (p_vertical) { n_h[c] = n_size[c] } else { n_w[c] = n_size[c] }
                used = used + n_size[c]
            } else if (mode_of == 2) {
                muts weight_two = n_size[c]
                if (weight_two < 1) { weight_two = 1 }
                weights = weights + weight_two
                if (p_vertical) { n_h[c] = 0 } else { n_w[c] = 0 }
            } else if (p_vertical) {
                lt want = natural_height(c, p_w)
                n_h[c] = want
                used = used + want
            } else {
                weights = weights + 1
                n_w[c] = 0
            }
        } else {
            hide_subtree(c)
        }
        pos = pos + 1
        c = n_next[c]
    }
    muts main_total = p_w
    if (p_vertical) { main_total = p_h }
    muts left = main_total - used
    if (left < 0) { left = 0 }
    muts weight_left = weights
    muts cursor_pos = p_x
    muts limit = p_x + p_w
    if (p_vertical) {
        cursor_pos = p_y
        limit = p_y + p_h
    }
    c = n_first[p_node]
    pos = 0
    while (c >= 0) {
        if (is_shown_child(p_node, pos)) {
            muts size_now = 0
            if (p_vertical) { size_now = n_h[c] } else { size_now = n_w[c] }
            muts is_flex = n_mode[c] == 2
            if (n_mode[c] == 0 && !p_vertical) { is_flex = true }
            if (is_flex) {
                muts weight_here = 1
                if (n_mode[c] == 2) {
                    weight_here = n_size[c]
                    if (weight_here < 1) { weight_here = 1 }
                }
                muts share = left
                if (weight_left > weight_here) { share = left * weight_here / weight_left }
                left = left - share
                weight_left = weight_left - weight_here
                size_now = share
            }
            if (cursor_pos + size_now > limit) { size_now = limit - cursor_pos }
            if (size_now < 0) { size_now = 0 }
            if (p_vertical) { layout_node(c, p_x, cursor_pos, p_w, size_now) }
            else { layout_node(c, cursor_pos, p_y, size_now, p_h) }
            cursor_pos = cursor_pos + size_now
        }
        pos = pos + 1
        c = n_next[c]
    }
}

fn layout_node(p_node: int, p_x: int, p_y: int, p_w: int, p_h: int) {
    set_rect(p_node, p_x, p_y, p_w, p_h)
    lt kind_name = n_kind[p_node]
    if (kind_name == "column") { layout_stack(p_node, p_x, p_y, p_w, p_h, true) }
    if (kind_name == "row") { layout_stack(p_node, p_x, p_y, p_w, p_h, false) }
    if (kind_name == "box") { layout_single(p_node, p_x + 1, p_y + 1, p_w - 2, p_h - 2) }
    if (kind_name == "pad") {
        lt gap = n_a[p_node]
        layout_single(p_node, p_x + gap, p_y + gap, p_w - 2 * gap, p_h - 2 * gap)
    }
    if (kind_name == "tabs") {
        if (n_flag[p_node] == 3) {
            lt side = sidebar_width(p_node, p_w)
            layout_pages(p_node, p_x + side + 1, p_y, p_w - side - 1, p_h)
        } else {
            layout_pages(p_node, p_x, p_y + 1, p_w, p_h - 1)
        }
    }
}

// A box or pad with one child gives it the whole inner area; several children are stacked.
fn layout_single(p_node: int, p_x: int, p_y: int, p_w: int, p_h: int) {
    if (n_nchild[p_node] == 1) { layout_node(n_first[p_node], p_x, p_y, p_w, p_h) }
    else { layout_stack(p_node, p_x, p_y, p_w, p_h, true) }
}

// The active tab page fills the page area; the other pages are hidden.
fn layout_pages(p_node: int, p_x: int, p_y: int, p_w: int, p_h: int) {
    muts position = 0
    muts c = n_first[p_node]
    while (c >= 0) {
        if (position == n_a[p_node]) { layout_node(c, p_x, p_y, p_w, p_h) }
        else { hide_subtree(c) }
        position = position + 1
        c = n_next[c]
    }
}

// Computes the rectangle of every widget for a screen of this size.
pub fn layout(p_width: int, p_height: int) {
    if (root_node < 0) { ret }
    layout_node(root_node, 0, 0, p_width, p_height)
}

// Rectangle of a widget as [x, y, width, height], or [] if the id is unknown.
pub fn rect_of(p_id: string): array {
    lt target = find(p_id)
    if (target < 0) { ret [] }
    ret [n_x[target], n_y[target], n_w[target], n_h[target]]
}

// ---- Painting ---------------------------------------------------------------
// Each widget paints itself only when its signature (geometry + content + focus +
// style) changed since the last frame, so idle frames emit nothing.

lt RESET = "\033[0m"
lt BORDERS = ["╭", "╮", "╰", "╯", "─", "│",
              "┌", "┐", "└", "┘", "─", "│",
              "╔", "╗", "╚", "╝", "═", "║",
              "┏", "┓", "┗", "┛", "━", "┃"]

fn tc(p_role: int): int { ret palette::theme_color(p_role) }

fn eff_fg(p_node: int, p_default: int): int {
    if (n_fg[p_node] == -2) { ret p_default }
    ret n_fg[p_node]
}
fn eff_bg(p_node: int, p_default: int): int {
    if (n_bg[p_node] == -2) { ret p_default }
    ret n_bg[p_node]
}
fn eff_attr(p_node: int, p_default: int): int {
    if (n_attr[p_node] < 0) { ret p_default }
    ret n_attr[p_node]
}
fn style_seq(p_node: int, p_fg: int, p_bg: int, p_attr: int): string {
    ret palette::sgr(eff_fg(p_node, p_fg), eff_bg(p_node, p_bg), eff_attr(p_node, p_attr))
}
fn style_sig(p_node: int): string {
    ret num(n_fg[p_node]) + "," + num(n_bg[p_node]) + "," + num(n_attr[p_node])
}
fn base_sig(p_node: int): string {
    ret num(epoch) + ":" + num(n_x[p_node]) + ":" + num(n_y[p_node]) + ":" +
        num(n_w[p_node]) + ":" + num(n_h[p_node]) + ":" + palette::current_theme()
}

fn contains_focus(p_node: int): bool {
    muts walker = focus_node
    while (walker >= 0) {
        if (walker == p_node) { ret true }
        walker = n_parent[walker]
    }
    ret false
}

fn blank_rows(p_x: int, p_y: int, p_w: int, p_from: int, p_h: int): string {
    muts out = ""
    muts r = p_from
    lt blank = spaces(p_w)
    while (r < p_h) {
        out = out + goto(p_x, p_y + r) + blank
        r = r + 1
    }
    ret out
}

fn aligned_row(p_x: int, p_y: int, p_w: int, p_text: string, p_mode: int, p_seq: string): string {
    lt fitted = screen::fit_text(p_text, p_w)
    muts lead = 0
    if (p_mode == 1) { lead = (p_w - fitted[1]) / 2 }
    if (p_mode == 2) { lead = p_w - fitted[1] }
    if (lead < 0) { lead = 0 }
    muts trail = p_w - fitted[1] - lead
    if (trail < 0) { trail = 0 }
    ret goto(p_x, p_y) + p_seq + spaces(lead) + fitted[0] + spaces(trail) + RESET
}

fn paint_label(p_node: int): string {
    lt sig = base_sig(p_node) + "|" + n_text[p_node] + "|" + num(n_flag[p_node]) + "|" + style_sig(p_node)
    if (n_sig[p_node] == sig) { ret "" }
    n_sig[p_node] = sig
    lt seq = style_seq(p_node, tc(7), -1, 0)
    ret aligned_row(n_x[p_node], n_y[p_node], n_w[p_node], n_text[p_node], n_flag[p_node], seq) +
        blank_rows(n_x[p_node], n_y[p_node], n_w[p_node], 1, n_h[p_node])
}

fn paint_paragraph(p_node: int): string {
    lt sig = base_sig(p_node) + "|" + n_text[p_node] + "|" + num(n_flag[p_node]) + "|" + style_sig(p_node)
    if (n_sig[p_node] == sig) { ret "" }
    n_sig[p_node] = sig
    lt seq = style_seq(p_node, tc(7), -1, 0)
    lt wrapped = wrap(n_text[p_node], n_w[p_node])
    muts out = ""
    muts r = 0
    while (r < n_h[p_node]) {
        muts line_text = ""
        if (r < wrapped.len()) { line_text = wrapped[r] }
        out = out + aligned_row(n_x[p_node], n_y[p_node] + r, n_w[p_node], line_text, n_flag[p_node], seq)
        r = r + 1
    }
    ret out
}

fn paint_button(p_node: int): string {
    lt focused = focus_node == p_node
    muts mark = "0"
    if (focused) { mark = "1" }
    lt sig = base_sig(p_node) + "|" + n_text[p_node] + "|" + mark + "|" + style_sig(p_node)
    if (n_sig[p_node] == sig) { ret "" }
    n_sig[p_node] = sig
    muts seq = ""
    if (focused) { seq = style_seq(p_node, tc(1), tc(0), 1) }
    else { seq = style_seq(p_node, tc(0), -1, 0) }
    lt fitted = screen::fit_text("[ " + n_text[p_node] + " ]", n_w[p_node])
    ret goto(n_x[p_node], n_y[p_node]) + seq + fitted[0] + RESET + spaces(n_w[p_node] - fitted[1]) +
        blank_rows(n_x[p_node], n_y[p_node], n_w[p_node], 1, n_h[p_node])
}

fn paint_checkbox(p_node: int): string {
    lt focused = focus_node == p_node
    muts mark = "0"
    if (focused) { mark = "1" }
    lt sig = base_sig(p_node) + "|" + n_text[p_node] + "|" + mark + "|" + num(n_a[p_node]) + "|" + style_sig(p_node)
    if (n_sig[p_node] == sig) { ret "" }
    n_sig[p_node] = sig
    muts box_text = "[ ] "
    if (n_a[p_node] == 1) { box_text = "[x] " }
    muts seq = ""
    if (focused) { seq = style_seq(p_node, tc(1), tc(0), 1) }
    else { seq = style_seq(p_node, tc(7), -1, 0) }
    lt fitted = screen::fit_text(box_text + n_text[p_node], n_w[p_node])
    ret goto(n_x[p_node], n_y[p_node]) + seq + fitted[0] + RESET + spaces(n_w[p_node] - fitted[1]) +
        blank_rows(n_x[p_node], n_y[p_node], n_w[p_node], 1, n_h[p_node])
}

fn next_boundary(p_source: string, p_cursor: int): int {
    lt count = terminal::utf8_length(p_source, p_cursor)
    if (count < 1) { ret p_cursor }
    ret p_cursor + count
}

fn previous_boundary(p_source: string, p_cursor: int): int {
    muts offset = 0
    muts before = 0
    while (offset < p_cursor) {
        before = offset
        lt count = terminal::utf8_length(p_source, offset)
        if (count < 1) { ret before }
        offset = offset + count
    }
    ret before
}

// Keeps the cursor inside the value and scrolls the field so it stays visible.
fn adjust_input(p_node: int) {
    lt content = n_text[p_node]
    lt length = content.len()
    muts cur = n_a[p_node]
    if (cur > length) { cur = length }
    if (cur < 0) { cur = 0 }
    muts first_visible = n_b[p_node]
    if (first_visible > cur) { first_visible = cur }
    if (first_visible < 0) { first_visible = 0 }
    lt room = n_w[p_node] - 3
    muts guard = 0
    while (guard < 4096) {
        lt seg_w = text_width(slice_bytes(content, first_visible, cur))
        if (seg_w <= room) { break }
        lt step = terminal::utf8_length(content, first_visible)
        if (step < 1) { break }
        first_visible = first_visible + step
        guard = guard + 1
    }
    n_a[p_node] = cur
    n_b[p_node] = first_visible
}

fn paint_input(p_node: int): string {
    lt focused = focus_node == p_node
    lt field = n_w[p_node] - 2
    if (field < 1) { ret "" }
    lt content = n_text[p_node]
    if (focused) { adjust_input(p_node) }
    muts mark = "u"
    if (focused) { mark = "f" + num(n_a[p_node]) + "," + num(n_b[p_node]) }
    lt sig = base_sig(p_node) + "|" + mark + "|" + content + "|" + n_hint[p_node] + "|" + style_sig(p_node)
    if (n_sig[p_node] == sig) { ret "" }
    n_sig[p_node] = sig
    lt x0 = n_x[p_node]
    lt y0 = n_y[p_node]
    muts bracket_color = tc(2)
    if (focused) { bracket_color = tc(0) }
    lt bracket = style_seq(p_node, bracket_color, -1, 0)
    muts body = ""
    if (!focused) {
        muts shown = content
        muts body_seq = style_seq(p_node, tc(7), -1, 0)
        if (content == "") {
            shown = n_hint[p_node]
            body_seq = palette::sgr(tc(2), -1, 2)
        }
        lt fitted = screen::fit_text(shown, field)
        body = body_seq + fitted[0] + RESET + spaces(field - fitted[1])
    } else {
        lt cur = n_a[p_node]
        lt first_visible = n_b[p_node]
        lt before = slice_bytes(content, first_visible, cur)
        lt before_w = text_width(before)
        lt glyph_len = terminal::utf8_length(content, cur)
        muts under = " "
        if (glyph_len > 0) { under = slice_bytes(content, cur, cur + glyph_len) }
        lt under_w = text_width(under)
        lt after = tail_bytes(content, cur + glyph_len)
        lt room_after = field - before_w - under_w
        muts after_fit = ["", 0]
        if (room_after > 0) { after_fit = screen::fit_text(after, room_after) }
        lt text_seq = style_seq(p_node, tc(7), -1, 0)
        lt used_cells = before_w + under_w + after_fit[1]
        body = text_seq + before + RESET + palette::sgr(tc(1), tc(0), 0) + under + RESET +
               text_seq + after_fit[0] + RESET + spaces(field - used_cells)
    }
    ret goto(x0, y0) + bracket + "[" + RESET + body + bracket + "]" + RESET +
        blank_rows(x0, y0, n_w[p_node], 1, n_h[p_node])
}

fn paint_progress(p_node: int): string {
    muts pct = n_a[p_node]
    if (pct < 0) { pct = 0 }
    if (pct > 100) { pct = 100 }
    lt sig = base_sig(p_node) + "|" + num(pct) + "|" + n_text[p_node] + "|" + style_sig(p_node) + "|" + num(n_flag[p_node])
    if (n_sig[p_node] == sig) { ret "" }
    n_sig[p_node] = sig
    lt width_all = n_w[p_node]
    muts label_cells = 0
    muts label_part = ""
    if (n_text[p_node] != "") {
        lt label_fit = screen::fit_text(n_text[p_node], width_all / 3)
        label_part = label_fit[0] + " "
        label_cells = label_fit[1] + 1
    }
    muts pct_text = num(pct) + "%"
    muts lead_pad = 4 - pct_text.len()
    if (lead_pad < 0) { lead_pad = 0 }
    pct_text = spaces(lead_pad) + pct_text
    lt bar_w = width_all - label_cells - 5
    muts body = ""
    if (bar_w < 3) {
        body = pct_text
    } else {
        lt filled = bar_w * pct / 100
        muts bar_color = tc(0)
        if (pct >= 100) { bar_color = tc(4) }
        lt off_seq = palette::sgr(tc(3), -1, 0)
        muts on_part = ""
        if (n_flag[p_node] == 1) {
            // Gradient: every filled cell is a blend between the two colours.
            muts cell_at = 0
            while (cell_at < filled) {
                muts position = 0
                if (bar_w > 1) { position = cell_at * 100 / (bar_w - 1) }
                on_part = on_part + palette::sgr(palette::mix(n_fg[p_node], n_bg[p_node], position), -1, 0) + "█"
                cell_at = cell_at + 1
            }
        } else {
            on_part = palette::sgr(eff_fg(p_node, bar_color), -1, 0) + repeat_glyph("█", filled)
        }
        body = on_part + off_seq + repeat_glyph("░", bar_w - filled) + RESET + " " + pct_text
    }
    lt head = style_seq(p_node, tc(7), -1, 0)
    ret goto(n_x[p_node], n_y[p_node]) + head + label_part + RESET + body +
        blank_rows(n_x[p_node], n_y[p_node], width_all, 1, n_h[p_node])
}

fn paint_separator(p_node: int): string {
    lt sig = base_sig(p_node) + "|" + num(n_flag[p_node]) + "|" + style_sig(p_node)
    if (n_sig[p_node] == sig) { ret "" }
    n_sig[p_node] = sig
    lt seq = palette::sgr(eff_fg(p_node, tc(3)), eff_bg(p_node, -1), 0)
    muts out = ""
    if (n_flag[p_node] == 1) {
        muts r = 0
        while (r < n_h[p_node]) {
            out = out + goto(n_x[p_node], n_y[p_node] + r) + seq + "│"
            r = r + 1
        }
        ret out + RESET
    }
    out = goto(n_x[p_node], n_y[p_node]) + seq + repeat_glyph("─", n_w[p_node]) + RESET
    ret out + blank_rows(n_x[p_node], n_y[p_node], n_w[p_node], 1, n_h[p_node])
}

fn paint_spacer(p_node: int): string {
    lt sig = base_sig(p_node)
    if (n_sig[p_node] == sig) { ret "" }
    n_sig[p_node] = sig
    ret RESET + blank_rows(n_x[p_node], n_y[p_node], n_w[p_node], 0, n_h[p_node])
}

fn adjust_list(p_node: int) {
    lt count = n_item_count[p_node]
    muts selected_now = n_a[p_node]
    if (selected_now >= count) { selected_now = count - 1 }
    if (selected_now < 0) { selected_now = 0 }
    muts top_row = n_b[p_node]
    lt rows_visible = n_h[p_node]
    if (selected_now < top_row) { top_row = selected_now }
    if (selected_now >= top_row + rows_visible) { top_row = selected_now - rows_visible + 1 }
    if (top_row > count - rows_visible) { top_row = count - rows_visible }
    if (top_row < 0) { top_row = 0 }
    n_a[p_node] = selected_now
    n_b[p_node] = top_row
}

fn paint_list(p_node: int): string {
    adjust_list(p_node)
    lt focused = focus_node == p_node
    muts mark = "0"
    if (focused) { mark = "1" }
    // n_wrap_count doubles as the content version of a list (see set_items).
    lt sig = base_sig(p_node) + "|" + num(n_a[p_node]) + "|" + num(n_b[p_node]) + "|" + mark + "|" +
             num(n_wrap_count[p_node]) + "|" + num(n_item_count[p_node]) + "|" + style_sig(p_node)
    if (n_sig[p_node] == sig) { ret "" }
    n_sig[p_node] = sig
    lt count = n_item_count[p_node]
    lt rows_visible = n_h[p_node]
    muts content_w = n_w[p_node]
    muts with_bar = false
    if (count > rows_visible && content_w > 4) {
        with_bar = true
        content_w = content_w - 1
    }
    muts thumb = -1
    if (with_bar) {
        muts span = count - rows_visible
        if (span < 1) { span = 1 }
        thumb = n_b[p_node] * (rows_visible - 1) / span
    }
    lt normal_seq = style_seq(p_node, tc(7), -1, 0)
    muts out = ""
    muts r = 0
    while (r < rows_visible) {
        lt index = n_b[p_node] + r
        muts line_text = ""
        muts seq = normal_seq
        if (index < count) {
            muts prefix = "  "
            if (index == n_a[p_node]) {
                prefix = "▸ "
                if (focused) { seq = palette::sgr(eff_fg(p_node, tc(1)), eff_bg(p_node, tc(0)), 1) }
                else { seq = palette::sgr(eff_fg(p_node, tc(0)), -1, 1) }
            }
            line_text = prefix + item_pool[n_item_start[p_node] + index]
        }
        lt fitted = screen::fit_text(line_text, content_w)
        out = out + goto(n_x[p_node], n_y[p_node] + r) + seq + fitted[0] + spaces(content_w - fitted[1]) + RESET
        if (with_bar) {
            if (r == thumb) { out = out + palette::sgr(tc(0), -1, 0) + "┃" + RESET }
            else { out = out + palette::sgr(tc(3), -1, 0) + "│" + RESET }
        }
        r = r + 1
    }
    ret out
}

// Header of every tabs variant. Sidebar (3) paints its own column of titles.
fn tab_header(p_node: int): string {
    lt focused = focus_node == p_node
    lt mode = n_flag[p_node]
    lt total = n_item_count[p_node]
    if (mode == 3) { ret sidebar_header(p_node, focused) }
    muts out = goto(n_x[p_node], n_y[p_node])
    muts used = 0
    muts t = 0
    while (t < total && used < n_w[p_node]) {
        lt active = t == n_a[p_node]
        muts seq = palette::sgr(tc(2), -1, 0)
        muts left_mark = " "
        muts right_mark = " "
        if (mode == 0) {
            if (active) {
                if (focused) { seq = palette::sgr(tc(1), tc(0), 1) } else { seq = palette::sgr(tc(0), -1, 9) }
            }
        } else if (mode == 1) {
            if (active) {
                seq = palette::sgr(tc(0), -1, 1)
                if (focused) { seq = palette::sgr(tc(1), tc(0), 1) }
                left_mark = "["
                right_mark = "]"
            }
        } else if (mode == 2) {
            if (active) { seq = palette::sgr(tc(1), tc(0), 1) } else { seq = palette::sgr(tc(7), -1, 0) }
        } else {
            if (t < n_a[p_node]) { seq = palette::sgr(tc(4), -1, 0) }
            if (active) { seq = palette::sgr(tc(0), -1, 1) }
        }
        lt fitted = screen::fit_text(left_mark + tab_label(p_node, t) + right_mark, n_w[p_node] - used)
        out = out + seq + fitted[0] + RESET
        used = used + fitted[1]
        if (t < total - 1 && used < n_w[p_node]) {
            if (mode == 0) { out = out + palette::sgr(tc(3), -1, 0) + "│" + RESET }
            else if (mode == 4) { out = out + palette::sgr(tc(3), -1, 0) + "›" + RESET }
            else { out = out + " " }
            used = used + 1
        }
        t = t + 1
    }
    ret out + spaces(n_w[p_node] - used)
}

fn sidebar_header(p_node: int, p_focused: bool): string {
    lt side = sidebar_width(p_node, n_w[p_node])
    lt total = n_item_count[p_node]
    muts out = ""
    muts r = 0
    while (r < n_h[p_node]) {
        muts cell = spaces(side)
        if (r < total) {
            lt active = r == n_a[p_node]
            muts seq = palette::sgr(tc(7), -1, 0)
            muts marker = "  "
            if (active) {
                marker = "▌ "
                if (p_focused) { seq = palette::sgr(tc(1), tc(0), 1) } else { seq = palette::sgr(tc(0), -1, 1) }
            }
            lt fitted = screen::fit_text(marker + tab_title(p_node, r), side)
            cell = seq + fitted[0] + spaces(side - fitted[1]) + RESET
        }
        out = out + goto(n_x[p_node], n_y[p_node] + r) + cell + palette::sgr(tc(3), -1, 0) + "│" + RESET
        r = r + 1
    }
    ret out
}

// Index of the tab under a header column (top variants), or -1.
fn tab_at_column(p_node: int, p_column: int): int {
    muts used = 0
    muts t = 0
    lt total = n_item_count[p_node]
    while (t < total) {
        lt cells = text_width(tab_label(p_node, t)) + 2
        if (p_column >= used && p_column < used + cells) { ret t }
        used = used + cells + 1
        t = t + 1
    }
    ret -1
}

fn adjust_markdown(p_node: int) {
    ensure_markdown(p_node, n_w[p_node])
    muts top_row = n_a[p_node]
    lt count = n_item_count[p_node]
    if (top_row > count - n_h[p_node]) { top_row = count - n_h[p_node] }
    if (top_row < 0) { top_row = 0 }
    n_a[p_node] = top_row
}

fn paint_markdown(p_node: int): string {
    adjust_markdown(p_node)
    lt focused = focus_node == p_node
    muts mark = "0"
    if (focused) { mark = "1" }
    lt sig = base_sig(p_node) + "|" + num(n_a[p_node]) + "|" + mark + "|" + n_wrap_sig[p_node] + "|" +
             num(n_item_count[p_node]) + "|" + num(n_text[p_node].len())
    if (n_sig[p_node] == sig) { ret "" }
    n_sig[p_node] = sig
    lt count = n_item_count[p_node]
    lt rows_visible = n_h[p_node]
    lt content_w = n_w[p_node] - 1
    muts thumb = -1
    if (count > rows_visible) {
        muts span = count - rows_visible
        if (span < 1) { span = 1 }
        thumb = n_a[p_node] * (rows_visible - 1) / span
    }
    muts bar_color = tc(3)
    if (focused) { bar_color = tc(0) }
    muts out = ""
    muts r = 0
    while (r < rows_visible) {
        lt index = n_a[p_node] + r
        muts line_text = ""
        if (index < count) { line_text = item_pool[n_item_start[p_node] + index] }
        // ESC [ n X erases n cells without moving the cursor: clears the row, then draws it.
        out = out + goto(n_x[p_node], n_y[p_node] + r) + RESET + "\033[" + num(content_w) + "X" + line_text + RESET
        out = out + goto(n_x[p_node] + content_w, n_y[p_node] + r)
        if (thumb == r) { out = out + palette::sgr(bar_color, -1, 0) + "┃" + RESET }
        else if (count > rows_visible) { out = out + palette::sgr(tc(3), -1, 0) + "│" + RESET }
        else { out = out + " " }
        r = r + 1
    }
    ret out
}

fn rects_sig(p_node: int): string {
    muts sig = ""
    muts c = n_first[p_node]
    muts pos = 0
    while (c >= 0) {
        if (is_shown_child(p_node, pos)) {
            sig = sig + num(n_x[c]) + "," + num(n_y[c]) + "," + num(n_w[c]) + "," + num(n_h[c]) + ";"
        }
        pos = pos + 1
        c = n_next[c]
    }
    ret sig
}

fn container_sig(p_node: int, p_extra: string): string {
    ret base_sig(p_node) + "|" + p_extra + "|" + rects_sig(p_node)
}

fn box_frame(p_node: int): string {
    lt x0 = n_x[p_node]
    lt y0 = n_y[p_node]
    lt w0 = n_w[p_node]
    lt h0 = n_h[p_node]
    if (w0 < 2 || h0 < 2) { ret RESET + blank_rows(x0, y0, w0, 0, h0) }
    lt mode_base = n_flag[p_node] * 6
    muts frame_color = tc(3)
    if (contains_focus(p_node)) { frame_color = tc(0) }
    lt line_seq = palette::sgr(eff_fg(p_node, frame_color), eff_bg(p_node, -1), eff_attr(p_node, 0))
    lt title_seq = palette::sgr(tc(0), -1, 1)
    lt hbar = BORDERS[mode_base + 4]
    lt inner = w0 - 2
    muts top = goto(x0, y0) + line_seq + BORDERS[mode_base]
    if (n_text[p_node] == "" || inner < 5) {
        top = top + repeat_glyph(hbar, inner)
    } else {
        lt fitted = screen::fit_text(" " + n_text[p_node] + " ", inner - 2)
        top = top + hbar + title_seq + fitted[0] + line_seq + repeat_glyph(hbar, inner - 1 - fitted[1])
    }
    top = top + BORDERS[mode_base + 1] + RESET
    muts out = top
    muts r = 1
    lt vbar = BORDERS[mode_base + 5]
    while (r < h0 - 1) {
        out = out + goto(x0, y0 + r) + line_seq + vbar + RESET + spaces(inner) + line_seq + vbar + RESET
        r = r + 1
    }
    out = out + goto(x0, y0 + h0 - 1) + line_seq + BORDERS[mode_base + 2] + repeat_glyph(hbar, inner) +
          BORDERS[mode_base + 3] + RESET
    ret out
}

fn extra_sig(p_node: int): string {
    lt kind_name = n_kind[p_node]
    muts mark = "0"
    if (contains_focus(p_node)) { mark = "1" }
    if (kind_name == "box") { ret n_text[p_node] + "|" + num(n_flag[p_node]) + "|" + mark + "|" + style_sig(p_node) }
    if (kind_name == "tabs") {
        ret num(n_a[p_node]) + "|" + mark + "|" + num(n_item_count[p_node]) + "|" + num(n_wrap_count[p_node]) + "|" + num(n_flag[p_node])
    }
    ret ""
}

// A repainted container wipes its area, so everything inside must paint again.
fn reset_sigs(p_node: int) {
    muts c = n_first[p_node]
    while (c >= 0) {
        n_sig[c] = ""
        reset_sigs(c)
        c = n_next[c]
    }
}

fn paint_container(p_node: int): string {
    lt kind_name = n_kind[p_node]
    lt sig = container_sig(p_node, extra_sig(p_node))
    muts out = ""
    if (n_sig[p_node] != sig) {
        if (kind_name == "box") { out = box_frame(p_node) }
        else {
            out = RESET + blank_rows(n_x[p_node], n_y[p_node], n_w[p_node], 0, n_h[p_node])
            if (kind_name == "tabs") { out = out + tab_header(p_node) }
        }
        n_sig[p_node] = sig
        reset_sigs(p_node)
    }
    muts c = n_first[p_node]
    muts pos = 0
    while (c >= 0) {
        if (is_shown_child(p_node, pos)) { out = out + paint_node(c) }
        pos = pos + 1
        c = n_next[c]
    }
    ret out
}

fn paint_node(p_node: int): string {
    if (n_w[p_node] <= 0 || n_h[p_node] <= 0) { ret "" }
    lt kind_name = n_kind[p_node]
    if (is_container(kind_name)) { ret paint_container(p_node) }
    if (kind_name == "label") { ret paint_label(p_node) }
    if (kind_name == "paragraph") { ret paint_paragraph(p_node) }
    if (kind_name == "button") { ret paint_button(p_node) }
    if (kind_name == "input") { ret paint_input(p_node) }
    if (kind_name == "checkbox") { ret paint_checkbox(p_node) }
    if (kind_name == "progress") { ret paint_progress(p_node) }
    if (kind_name == "separator") { ret paint_separator(p_node) }
    if (kind_name == "list") { ret paint_list(p_node) }
    if (kind_name == "markdown") { ret paint_markdown(p_node) }
    if (kind_name == "spacer") { ret paint_spacer(p_node) }
    ret ""
}

// ---- Events produced by the engine --------------------------------------------
// action [action, payload, 0, 0, id]  button pressed, Enter in an input or a list
// change [change, payload, 0, 0, id]  checkbox toggled, list selection or tab changed

fn push_event(p_kind: string, p_arg: int, p_id: string) {
    out_kind = out_kind.push(p_kind)
    out_arg = out_arg.push(p_arg)
    out_id = out_id.push(p_id)
}

pub fn has_event(): bool { ret out_head < out_kind.len() }

pub fn next_event(): array {
    if (out_head >= out_kind.len()) { ret [] }
    lt at = out_head
    lt result = [out_kind[at], out_arg[at], 0, 0, out_id[at]]
    out_head = out_head + 1
    if (out_head >= out_kind.len()) {
        out_kind = []
        out_arg = []
        out_id = []
        out_head = 0
    }
    ret result
}

// ---- Focus ----------------------------------------------------------------------

muts focus_list = []

fn collect_focusable(p_node: int) {
    lt kind_name = n_kind[p_node]
    if (is_focusable(kind_name)) { focus_list = focus_list.push(p_node) }
    muts c = n_first[p_node]
    muts pos = 0
    while (c >= 0) {
        if (is_shown_child(p_node, pos)) { collect_focusable(c) }
        pos = pos + 1
        c = n_next[c]
    }
}

fn rebuild_focus_list() {
    focus_list = []
    if (root_node >= 0) { collect_focusable(root_node) }
}

pub fn focus_first(): bool {
    rebuild_focus_list()
    dirty = true
    if (focus_list.len() < 1) {
        focus_node = -1
        ret false
    }
    focus_node = focus_list[0]
    ret true
}

fn focus_step(p_direction: int): bool {
    rebuild_focus_list()
    lt total = focus_list.len()
    dirty = true
    if (total < 1) {
        focus_node = -1
        ret false
    }
    muts position = -1
    muts k = 0
    while (k < total) {
        if (focus_list[k] == focus_node) { position = k }
        k = k + 1
    }
    if (position < 0) {
        if (p_direction > 0) { focus_node = focus_list[0] } else { focus_node = focus_list[total - 1] }
        ret true
    }
    muts target = position + p_direction
    if (target < 0) { target = total - 1 }
    if (target >= total) { target = 0 }
    focus_node = focus_list[target]
    ret true
}

pub fn focus_next(): bool { ret focus_step(1) }
pub fn focus_previous(): bool { ret focus_step(-1) }

pub fn focus_id(p_id: string): bool {
    lt target = find(p_id)
    if (target < 0) { ret false }
    if (!is_focusable(n_kind[target])) { ret false }
    focus_node = target
    dirty = true
    ret true
}

pub fn focused_id(): string {
    if (focus_node < 0) { ret "" }
    ret n_id[focus_node]
}

pub fn is_focused(p_id: string): bool {
    lt target = find(p_id)
    ret target >= 0 && target == focus_node
}

pub fn input_focused(): bool {
    if (focus_node < 0) { ret false }
    ret n_kind[focus_node] == "input"
}

// ---- Text input editing -----------------------------------------------------------

fn edit_input(p_node: int, p_code: int, p_text: string): bool {
    muts content = n_text[p_node]
    lt length = content.len()
    muts cur = n_a[p_node]
    if (cur > length) { cur = length }
    if (p_code == 1004) {
        if (cur > 0) { cur = previous_boundary(content, cur) }
        n_a[p_node] = cur
        ret true
    }
    if (p_code == 1003) {
        if (cur < length) { cur = next_boundary(content, cur) }
        n_a[p_node] = cur
        ret true
    }
    if (p_code == 1005 || p_code == 1) {
        n_a[p_node] = 0
        ret true
    }
    if (p_code == 1006 || p_code == 5) {
        n_a[p_node] = length
        ret true
    }
    if (p_code == 8 || p_code == 127) {
        if (cur > 0) {
            lt start = previous_boundary(content, cur)
            n_text[p_node] = slice_bytes(content, 0, start) + tail_bytes(content, cur)
            n_a[p_node] = start
        }
        ret true
    }
    if (p_code == 1007) {
        if (cur < length) {
            n_text[p_node] = slice_bytes(content, 0, cur) + tail_bytes(content, next_boundary(content, cur))
        }
        ret true
    }
    if (p_code == 21) {
        n_text[p_node] = tail_bytes(content, cur)
        n_a[p_node] = 0
        ret true
    }
    if (p_code == 11) {
        n_text[p_node] = slice_bytes(content, 0, cur)
        ret true
    }
    if (p_text != "") {
        n_text[p_node] = slice_bytes(content, 0, cur) + p_text + tail_bytes(content, cur)
        n_a[p_node] = cur + p_text.len()
        ret true
    }
    ret false
}

// ---- Keyboard ------------------------------------------------------------------------

fn move_selection(p_node: int, p_target: int) {
    lt count = n_item_count[p_node]
    muts wanted = p_target
    if (wanted >= count) { wanted = count - 1 }
    if (wanted < 0) { wanted = 0 }
    if (count < 1) { ret }
    if (wanted != n_a[p_node]) {
        n_a[p_node] = wanted
        push_event("change", wanted, n_id[p_node])
    }
}

fn switch_tab(p_node: int, p_target: int) {
    lt count = n_item_count[p_node]
    if (count < 1) { ret }
    muts wanted = p_target
    if (wanted < 0) { wanted = count - 1 }
    if (wanted >= count) { wanted = 0 }
    if (wanted != n_a[p_node]) {
        n_a[p_node] = wanted
        n_wrap_count[p_node] = n_wrap_count[p_node] + 1
        // A focused widget on the page that just got hidden is handled by fix_focus().
        push_event("change", wanted, n_id[p_node])
    }
}

// Scrolls a markdown view to a first visible line (clamped when painting).
fn scroll_view(p_node: int, p_line: int) {
    muts wanted = p_line
    lt limit = n_item_count[p_node] - n_h[p_node]
    if (wanted > limit) { wanted = limit }
    if (wanted < 0) { wanted = 0 }
    n_a[p_node] = wanted
}

fn toggle_checkbox(p_node: int) {
    if (n_a[p_node] == 1) { n_a[p_node] = 0 } else { n_a[p_node] = 1 }
    push_event("change", n_a[p_node], n_id[p_node])
}

// Feeds one key to the focused widget. Tab / Shift+Tab move the focus.
pub fn handle_key(p_code: int, p_text: string) {
    if (root_node < 0) { ret }
    dirty = true
    if (p_code == 9) {
        focus_step(1)
        ret
    }
    if (p_code == 1010) {
        focus_step(-1)
        ret
    }
    if (focus_node < 0) { ret }
    lt kind_name = n_kind[focus_node]
    if (kind_name == "button") {
        if (p_code == 13 || p_code == 32) { push_event("action", 0, n_id[focus_node]) }
        ret
    }
    if (kind_name == "checkbox") {
        if (p_code == 13 || p_code == 32) { toggle_checkbox(focus_node) }
        ret
    }
    if (kind_name == "input") {
        if (p_code == 13) {
            push_event("action", 13, n_id[focus_node])
            ret
        }
        edit_input(focus_node, p_code, p_text)
        ret
    }
    if (kind_name == "list") {
        lt current = n_a[focus_node]
        lt page = n_h[focus_node]
        if (p_code == 1001) { move_selection(focus_node, current - 1) }
        if (p_code == 1002) { move_selection(focus_node, current + 1) }
        if (p_code == 1005) { move_selection(focus_node, 0) }
        if (p_code == 1006) { move_selection(focus_node, n_item_count[focus_node] - 1) }
        if (p_code == 1008) { move_selection(focus_node, current - page) }
        if (p_code == 1009) { move_selection(focus_node, current + page) }
        if (p_code == 13 && n_item_count[focus_node] > 0) { push_event("action", n_a[focus_node], n_id[focus_node]) }
        ret
    }
    if (kind_name == "tabs") {
        // The sidebar variant stacks its titles vertically, so it uses Up/Down.
        muts back_key = 1004
        muts forward_key = 1003
        if (n_flag[focus_node] == 3) {
            back_key = 1001
            forward_key = 1002
        }
        if (p_code == back_key) { switch_tab(focus_node, n_a[focus_node] - 1) }
        if (p_code == forward_key) { switch_tab(focus_node, n_a[focus_node] + 1) }
        if (p_code == 1005) { switch_tab(focus_node, 0) }
        if (p_code == 1006) { switch_tab(focus_node, n_item_count[focus_node] - 1) }
        ret
    }
    if (kind_name == "markdown") {
        lt step_page = n_h[focus_node] - 1
        if (p_code == 1001 || p_code == 107) { scroll_view(focus_node, n_a[focus_node] - 1) }
        if (p_code == 1002 || p_code == 106) { scroll_view(focus_node, n_a[focus_node] + 1) }
        if (p_code == 1008 || p_code == 98) { scroll_view(focus_node, n_a[focus_node] - step_page) }
        if (p_code == 1009 || p_code == 32) { scroll_view(focus_node, n_a[focus_node] + step_page) }
        if (p_code == 1005) { scroll_view(focus_node, 0) }
        if (p_code == 1006) { scroll_view(focus_node, n_item_count[focus_node]) }
        ret
    }
}

// ---- Mouse ------------------------------------------------------------------------------

fn hit_test(p_node: int, p_x: int, p_y: int): int {
    if (p_x < n_x[p_node] || p_y < n_y[p_node]) { ret -1 }
    if (p_x >= n_x[p_node] + n_w[p_node] || p_y >= n_y[p_node] + n_h[p_node]) { ret -1 }
    muts c = n_first[p_node]
    muts pos = 0
    while (c >= 0) {
        if (is_shown_child(p_node, pos)) {
            lt found = hit_test(c, p_x, p_y)
            if (found >= 0) { ret found }
        }
        pos = pos + 1
        c = n_next[c]
    }
    ret p_node
}

fn focusable_ancestor(p_node: int): int {
    muts walker = p_node
    while (walker >= 0) {
        if (is_focusable(n_kind[walker])) { ret walker }
        walker = n_parent[walker]
    }
    ret -1
}

fn kind_ancestor(p_node: int, p_kind: string): int {
    muts walker = p_node
    while (walker >= 0) {
        if (n_kind[walker] == p_kind) { ret walker }
        walker = n_parent[walker]
    }
    ret -1
}

fn click_input(p_node: int, p_x: int) {
    lt content = n_text[p_node]
    lt length = content.len()
    muts wanted = p_x - (n_x[p_node] + 1)
    if (wanted < 0) { wanted = 0 }
    muts offset = n_b[p_node]
    muts column_used = 0
    while (offset < length) {
        lt glyph_len = terminal::utf8_length(content, offset)
        if (glyph_len < 1) { break }
        lt glyph_cells = terminal::cell_width(content, offset)
        if (column_used + glyph_cells > wanted) { break }
        column_used = column_used + glyph_cells
        offset = offset + glyph_len
    }
    n_a[p_node] = offset
}

// Mouse event: left click focuses and activates, the wheel moves list selections.
pub fn handle_mouse(p_button: int, p_x: int, p_y: int, p_kind: string) {
    if (root_node < 0) { ret }
    lt hit = hit_test(root_node, p_x, p_y)
    if (hit < 0) { ret }
    dirty = true
    if (p_kind == "wheel") {
        lt scroller = kind_ancestor(hit, "list")
        if (scroller >= 0) {
            if (p_button == 64) { move_selection(scroller, n_a[scroller] - 1) }
            else { move_selection(scroller, n_a[scroller] + 1) }
        }
        lt reader = kind_ancestor(hit, "markdown")
        if (reader >= 0) {
            if (p_button == 64) { scroll_view(reader, n_a[reader] - 3) }
            else { scroll_view(reader, n_a[reader] + 3) }
        }
        ret
    }
    if (p_kind != "press" || p_button != 0) { ret }
    lt target = focusable_ancestor(hit)
    if (target < 0) { ret }
    focus_node = target
    lt kind_name = n_kind[target]
    if (kind_name == "button") { push_event("action", 0, n_id[target]) }
    if (kind_name == "checkbox") { toggle_checkbox(target) }
    if (kind_name == "input") { click_input(target, p_x) }
    if (kind_name == "list") {
        lt clicked = n_b[target] + (p_y - n_y[target])
        if (clicked < n_item_count[target]) {
            if (clicked == n_a[target]) { push_event("action", clicked, n_id[target]) }
            else { move_selection(target, clicked) }
        }
    }
    if (kind_name == "tabs") {
        if (n_flag[target] == 3) {
            lt row_index = p_y - n_y[target]
            if (p_x < n_x[target] + sidebar_width(target, n_w[target]) && row_index < n_item_count[target]) {
                switch_tab(target, row_index)
            }
        } else if (p_y == n_y[target]) {
            lt which = tab_at_column(target, p_x - n_x[target])
            if (which >= 0) { switch_tab(target, which) }
        }
    }
}

// ---- Reading and changing widgets by id --------------------------------------------------

pub fn exists(p_id: string): bool { ret find(p_id) >= 0 }

pub fn set_text(p_id: string, p_text: string) {
    lt target = find(p_id)
    if (target < 0) { ret }
    if (n_text[target] == p_text) { ret }
    n_text[target] = p_text
    if (n_kind[target] == "input") { n_a[target] = p_text.len() }
    if (n_kind[target] == "markdown") {
        n_a[target] = 0
        n_flag[target] = n_flag[target] + 1
    }
    dirty = true
}

// Caption of a label/button/checkbox/box, or the typed value of an input.
pub fn text_of(p_id: string): string {
    lt target = find(p_id)
    if (target < 0) { ret "" }
    ret n_text[target]
}

pub fn set_progress(p_id: string, p_percent: int) {
    lt target = find(p_id)
    if (target < 0) { ret }
    if (n_a[target] != p_percent) {
        n_a[target] = p_percent
        dirty = true
    }
}

pub fn progress_of(p_id: string): int {
    lt target = find(p_id)
    if (target < 0) { ret 0 }
    ret n_a[target]
}

pub fn set_checked(p_id: string, p_checked: bool) {
    lt target = find(p_id)
    if (target < 0) { ret }
    muts wanted = 0
    if (p_checked) { wanted = 1 }
    if (n_a[target] != wanted) {
        n_a[target] = wanted
        dirty = true
    }
}

pub fn checked(p_id: string): bool {
    lt target = find(p_id)
    if (target < 0) { ret false }
    ret n_a[target] == 1
}

// Replaces the items of a list, or the titles of a tabs widget.
pub fn set_items(p_id: string, p_items: array) {
    lt target = find(p_id)
    if (target < 0) { ret }
    store_items(target, p_items)
    n_wrap_count[target] = n_wrap_count[target] + 1
    if (n_a[target] >= p_items.len()) { n_a[target] = p_items.len() - 1 }
    if (n_a[target] < 0) { n_a[target] = 0 }
    dirty = true
}

// Replaces one item of a list (or one tab title), e.g. to show a badge: "Issues (12)".
pub fn set_item(p_id: string, p_index: int, p_text: string) {
    lt target = find(p_id)
    if (target < 0) { ret }
    if (p_index < 0 || p_index >= n_item_count[target]) { ret }
    item_pool[n_item_start[target] + p_index] = p_text
    n_wrap_count[target] = n_wrap_count[target] + 1
    dirty = true
}

pub fn item_count(p_id: string): int {
    lt target = find(p_id)
    if (target < 0) { ret 0 }
    ret n_item_count[target]
}

pub fn item_at(p_id: string, p_index: int): string {
    lt target = find(p_id)
    if (target < 0) { ret "" }
    if (p_index < 0 || p_index >= n_item_count[target]) { ret "" }
    ret item_pool[n_item_start[target] + p_index]
}

// Selected row of a list, or the active tab of a tabs widget.
pub fn selected(p_id: string): int {
    lt target = find(p_id)
    if (target < 0) { ret -1 }
    ret n_a[target]
}

pub fn selected_text(p_id: string): string {
    ret item_at(p_id, selected(p_id))
}

pub fn set_selected(p_id: string, p_index: int) {
    lt target = find(p_id)
    if (target < 0) { ret }
    if (n_kind[target] == "tabs") {
        switch_tab(target, p_index)
        dirty = true
        ret
    }
    muts wanted = p_index
    if (wanted >= n_item_count[target]) { wanted = n_item_count[target] - 1 }
    if (wanted < 0) { wanted = 0 }
    n_a[target] = wanted
    dirty = true
}

pub fn set_style(p_id: string, p_fg: int, p_bg: int, p_attributes: int) {
    lt target = find(p_id)
    if (target < 0) { ret }
    n_fg[target] = p_fg
    n_bg[target] = p_bg
    n_attr[target] = p_attributes
    dirty = true
}

// ---- Rendering ------------------------------------------------------------------------------

pub fn invalidate() {
    force_clear = true
    dirty = true
}

pub fn request_redraw() { dirty = true }

// Smallest terminal the interface is laid out for; below it a message is shown instead.
pub fn set_minimum_size(p_width: int, p_height: int) {
    minimum_w = p_width
    minimum_h = p_height
    dirty = true
}

// A widget inside a tabs page that is not shown cannot keep the focus.
fn is_visible(p_node: int): bool {
    muts walker = p_node
    while (n_parent[walker] >= 0) {
        lt up = n_parent[walker]
        muts position = 0
        muts c = n_first[up]
        while (c >= 0 && c != walker) {
            position = position + 1
            c = n_next[c]
        }
        if (!is_shown_child(up, position)) { ret false }
        walker = up
    }
    ret true
}

fn fix_focus() {
    if (focus_node >= 0 && !is_visible(focus_node)) {
        lt owner = kind_ancestor(focus_node, "tabs")
        if (owner >= 0 && is_visible(owner)) { focus_node = owner } else { focus_first() }
    }
}

// Returns the escape sequences that bring the terminal up to date ("" when nothing changed).
pub fn render(p_width: int, p_height: int): string {
    if (root_node < 0) { ret "" }
    if (p_width < minimum_w || p_height < minimum_h) {
        if (was_too_small && p_width == screen_w && p_height == screen_h && !force_clear) { ret "" }
        was_too_small = true
        screen_w = p_width
        screen_h = p_height
        force_clear = false
        lt notice = "Terminal trop petit (" + num(p_width) + "x" + num(p_height) + "), minimum " + num(minimum_w) + "x" + num(minimum_h)
        lt shown = screen::fit_text(notice, p_width)
        ret "\033[2J" + goto(0, 0) + shown[0]
    }
    if (was_too_small) {
        was_too_small = false
        force_clear = true
    }
    muts prefix = ""
    if (p_width != screen_w || p_height != screen_h || force_clear) {
        screen_w = p_width
        screen_h = p_height
        force_clear = false
        epoch = epoch + 1
        prefix = "\033[2J"
        dirty = true
    }
    if (!dirty) { ret "" }
    fix_focus()
    layout(p_width, p_height)
    dirty = false
    lt body = paint_node(root_node)
    if (prefix == "" && body == "") { ret "" }
    ret prefix + body + RESET
}
