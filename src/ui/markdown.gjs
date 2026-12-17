// Markdown to styled terminal lines, in pure Goscript.
//
// render(text, width) returns an array of ready-to-print lines (they contain SGR styles and
// each one ends with a reset). Supported: # headings, paragraphs (wrapped), **bold**,
// *italic* / _italic_, ~~strike~~, `code`, [links](url) and ![images](url) as text, > quotes,
// - * + and 1. lists with nesting and [ ] / [x] tasks, ``` fenced code, --- rules, | tables |,
// HTML tags are dropped. Colors come from the active theme, so render again after use_theme.
//
// Results live in flat module-level arrays while rendering (Goscript cannot nest arrays at
// run time); the returned array is a flat array of strings.

import ..core.style as palette
import ..core.text as measure

muts md_lines = []

// Paragraph under construction (joined with spaces) and inline token tables.
muts para_text = ""
muts tok_text = []
muts tok_style = []
muts tok_space = []

lt RESET = "\033[0m"
lt DIGITS = "0123456789"

fn num(p_value: int): string { ret "" + p_value }

fn cells_of(p_text: string): int {
    lt fitted = measure::fit_text(p_text, 100000)
    ret fitted[1]
}

fn spaces(p_count: int): string {
    if (p_count <= 0) { ret "" }
    ret gpm_tui_repeat(" ", p_count)
}

fn repeat_glyph(p_glyph: string, p_count: int): string {
    if (p_count <= 0) { ret "" }
    ret gpm_tui_repeat(p_glyph, p_count)
}

fn slice_bytes(p_source: string, p_from: int, p_to: int): string {
    if (p_to <= p_from) { ret "" }
    ret gs_string_slice(p_source, num(p_from + 1), num(p_to))
}

fn tail_bytes(p_source: string, p_from: int): string {
    ret gs_string_slice(p_source, num(p_from + 1), num(p_source.len()))
}

fn starts(p_source: string, p_prefix: string): bool {
    ret gs_string_starts(p_source, p_prefix) == 1
}

// ---- Styles ---------------------------------------------------------------------
// A style is attributes (bit mask: 1 bold, 2 dim, 4 italic, 8 underline) + 16 * role.
// Roles: 0 text, 1 code, 2 link, 3 heading, 4 muted, 5 success, 6 danger.

fn role_color(p_role: int): int {
    if (p_role == 1) { ret palette::theme_color(5) }
    if (p_role == 2) { ret palette::theme_color(0) }
    if (p_role == 3) { ret palette::theme_color(0) }
    if (p_role == 4) { ret palette::theme_color(2) }
    if (p_role == 5) { ret palette::theme_color(4) }
    if (p_role == 6) { ret palette::theme_color(6) }
    ret palette::theme_color(7)
}

fn style_seq(p_style: int): string {
    ret palette::sgr(role_color(p_style / 16), -1, p_style % 16)
}

fn styled(p_text: string, p_style: int): string {
    if (p_text == "") { ret "" }
    ret style_seq(p_style) + p_text + RESET
}

fn has_bit(p_style: int, p_bit: int): bool { ret ((p_style % 16) / p_bit) % 2 == 1 }

// Adds the inline flags on top of a base style without adding a bit twice.
fn compose(p_base: int, p_bold: bool, p_italic: bool, p_strike: bool, p_link: bool, p_code: bool): int {
    muts attrs = p_base % 16
    muts role = p_base / 16
    if (p_bold && !has_bit(attrs, 1)) { attrs = attrs + 1 }
    if (p_strike && !has_bit(attrs, 2)) { attrs = attrs + 2 }
    if (p_italic && !has_bit(attrs, 4)) { attrs = attrs + 4 }
    if (p_link) {
        if (!has_bit(attrs, 8)) { attrs = attrs + 8 }
        role = 2
    }
    if (p_code) { role = 1 }
    ret attrs + 16 * role
}

// ---- Output helpers ---------------------------------------------------------------

fn add_line(p_line: string) { md_lines = md_lines.push(p_line) }

fn add_blank() {
    lt total = md_lines.len()
    if (total == 0) { ret }
    if (md_lines[total - 1] != "") { md_lines = md_lines.push("") }
}

// ---- Inline parsing ------------------------------------------------------------------

fn is_space_char(p_char: string): bool {
    ret p_char == " " || p_char == "\t" || p_char == "\n"
}

fn is_word_char(p_char: string): bool {
    ret !is_space_char(p_char) && p_char != "*" && p_char != "_" && p_char != "`" && p_char != "~" &&
        p_char != "[" && p_char != "]" && p_char != "(" && p_char != ")" && p_char != "." && p_char != "," &&
        p_char != ":" && p_char != ";" && p_char != "!" && p_char != "?" && p_char != "\"" && p_char != "'"
}

muts word_buf = ""
muts word_gap = false

fn push_token(p_style: int) {
    if (word_buf == "") { ret }
    tok_text = tok_text.push(word_buf)
    tok_style = tok_style.push(p_style)
    if (word_gap) { tok_space = tok_space.push(1) } else { tok_space = tok_space.push(0) }
    word_buf = ""
    word_gap = false
}

fn find_char(p_source: string, p_char: string, p_from: int, p_limit: int): int {
    muts k = p_from
    lt stop = p_source.len()
    muts bound = stop
    if (p_limit > 0 && p_from + p_limit < stop) { bound = p_from + p_limit }
    while (k < bound) {
        if (p_source[k] == p_char) { ret k }
        k = k + 1
    }
    ret -1
}

// Splits inline markup into word tokens with styles (tok_text / tok_style / tok_space).
fn inline_tokens(p_source: string, p_base: int) {
    tok_text = []
    tok_style = []
    tok_space = []
    word_buf = ""
    word_gap = false
    lt total = p_source.len()
    muts bold = false
    muts italic = false
    muts code = false
    muts strike = false
    muts link = false
    muts link_end = -1
    muts link_resume = -1
    muts i = 0
    while (i < total) {
        lt c = p_source[i]
        lt role_style = compose(p_base, bold, italic, strike, link, code)
        if (link && i >= link_end) {
            push_token(role_style)
            link = false
            i = link_resume
            word_gap = false
        } else if (code) {
            if (c == "`") {
                push_token(role_style)
                code = false
                i = i + 1
            } else if (is_space_char(c)) {
                push_token(role_style)
                word_gap = true
                i = i + 1
            } else {
                word_buf = word_buf + c
                i = i + 1
            }
        } else if (c == "\\" && i + 1 < total) {
            word_buf = word_buf + p_source[i + 1]
            i = i + 2
        } else if (c == "`") {
            push_token(role_style)
            code = true
            i = i + 1
        } else if (c == "<") {
            lt close = find_char(p_source, ">", i, 200)
            lt after = ""
            if (close > i + 1) { after = p_source[i + 1] }
            if (close > i + 1 && (after == "/" || after == "!" || gs_string_contains("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ", after) == 1)) {
                lt tag = gs_string_lower(slice_bytes(p_source, i + 1, close), 0)
                if (starts(tag, "br") || starts(tag, "/p") || starts(tag, "p")) {
                    push_token(role_style)
                    word_gap = true
                }
                i = close + 1
            } else {
                word_buf = word_buf + c
                i = i + 1
            }
        } else if (c == "!" && i + 1 < total && p_source[i + 1] == "[") {
            lt label_end = find_char(p_source, "]", i + 2, 300)
            if (label_end > 0 && label_end + 1 < total && p_source[label_end + 1] == "(") {
                lt url_end = find_char(p_source, ")", label_end + 2, 600)
                if (url_end > 0) {
                    push_token(role_style)
                    lt alt = slice_bytes(p_source, i + 2, label_end)
                    if (alt == "") { alt = "image" }
                    word_buf = "[" + alt + "]"
                    push_token(4 + 16 * 4)
                    i = url_end + 1
                } else { word_buf = word_buf + c
                    i = i + 1 }
            } else { word_buf = word_buf + c
                i = i + 1 }
        } else if (c == "[" ) {
            lt close_bracket = find_char(p_source, "]", i + 1, 400)
            if (close_bracket > 0 && close_bracket + 1 < total && p_source[close_bracket + 1] == "(") {
                lt close_paren = find_char(p_source, ")", close_bracket + 2, 800)
                if (close_paren > 0) {
                    push_token(role_style)
                    link = true
                    link_end = close_bracket
                    link_resume = close_paren + 1
                    i = i + 1
                } else { word_buf = word_buf + c
                    i = i + 1 }
            } else {
                word_buf = word_buf + c
                i = i + 1
            }
        } else if ((c == "*" || c == "_") && i + 1 < total && p_source[i + 1] == c) {
            // ** or __ : bold, but only at word boundaries for underscores
            muts before = " "
            if (i > 0) { before = p_source[i - 1] }
            if (c == "*" || is_space_char(before) || bold) {
                push_token(role_style)
                bold = !bold
                i = i + 2
            } else { word_buf = word_buf + c
                i = i + 1 }
        } else if (c == "~" && i + 1 < total && p_source[i + 1] == "~") {
            push_token(role_style)
            strike = !strike
            i = i + 2
        } else if (c == "*" || c == "_") {
            muts prev = " "
            if (i > 0) { prev = p_source[i - 1] }
            muts nxt = " "
            if (i + 1 < total) { nxt = p_source[i + 1] }
            muts toggles = false
            if (!italic && is_space_char(prev) && !is_space_char(nxt)) { toggles = true }
            if (italic && !is_space_char(prev) && (is_space_char(nxt) || !is_word_char(nxt))) { toggles = true }
            if (c == "*" && !italic && !is_space_char(nxt) && !is_word_char(prev)) { toggles = true }
            if (toggles) {
                push_token(role_style)
                italic = !italic
                i = i + 1
            } else {
                word_buf = word_buf + c
                i = i + 1
            }
        } else if (is_space_char(c)) {
            push_token(role_style)
            if (tok_text.len() > 0) { word_gap = true }
            i = i + 1
        } else {
            word_buf = word_buf + c
            i = i + 1
        }
    }
    push_token(compose(p_base, bold, italic, strike, link, code))
}

// ---- Wrapping ----------------------------------------------------------------------------

// Emits the current tokens as wrapped lines. The first line starts with p_first (already
// styled, p_first_cells wide), the following ones with spaces of the same width.
fn emit_tokens(p_first: string, p_first_cells: int, p_width: int) {
    muts available = p_width - p_first_cells
    if (available < 4) { available = 4 }
    muts line = p_first
    muts used = 0
    muts started = false
    muts line_count = 0
    muts t = 0
    lt total = tok_text.len()
    while (t < total) {
        muts piece = tok_text[t]
        lt piece_style = tok_style[t]
        muts gap = tok_space[t]
        muts piece_cells = cells_of(piece)
        // A token wider than a whole line is cut into line-sized chunks.
        muts guard = 0
        while (piece_cells > available && guard < 200) {
            if (used > 0) {
                add_line(line)
                line = spaces(p_first_cells)
                used = 0
                started = true
            }
            lt cut = measure::fit_text(piece, available)
            muts cut_text = cut[0]
            if (cut_text.len() < 1) { guard = 200 }
            add_line(line + styled(cut_text, piece_style))
            line = spaces(p_first_cells)
            piece = tail_bytes(piece, cut_text.len())
            piece_cells = cells_of(piece)
            gap = 0
            started = true
            guard = guard + 1
        }
        if (piece_cells > 0) {
            muts needed = piece_cells
            if (used > 0 && gap == 1) { needed = needed + 1 }
            if (used > 0 && used + needed > available) {
                add_line(line)
                line = spaces(p_first_cells)
                used = 0
                gap = 0
            }
            if (used > 0 && gap == 1) {
                line = line + " "
                used = used + 1
            }
            line = line + styled(piece, piece_style)
            used = used + piece_cells
        }
        t = t + 1
    }
    if (used > 0 || line_count == 0) { add_line(line) }
}

fn flush_paragraph(p_width: int) {
    if (para_text == "") { ret }
    inline_tokens(para_text, 0)
    para_text = ""
    if (tok_text.len() == 0) { ret }
    add_blank()
    emit_tokens("", 0, p_width)
}

// ---- Block helpers ------------------------------------------------------------------------

fn leading_spaces(p_source: string): int {
    muts k = 0
    lt total = p_source.len()
    muts count = 0
    while (k < total) {
        if (p_source[k] == " ") { count = count + 1 }
        else if (p_source[k] == "\t") { count = count + 4 }
        else { break }
        k = k + 1
    }
    ret count
}

fn trim_left(p_source: string): string {
    muts k = 0
    lt total = p_source.len()
    while (k < total && (p_source[k] == " " || p_source[k] == "\t")) { k = k + 1 }
    ret tail_bytes(p_source, k)
}

fn heading_level(p_trimmed: string): int {
    muts level = 0
    lt total = p_trimmed.len()
    while (level < total && p_trimmed[level] == "#") { level = level + 1 }
    if (level < 1 || level > 6) { ret 0 }
    if (level >= total || p_trimmed[level] != " ") { ret 0 }
    ret level
}

fn is_rule(p_trimmed: string): bool {
    if (p_trimmed.len() < 3) { ret false }
    lt marker = p_trimmed[0]
    if (marker != "-" && marker != "*" && marker != "_") { ret false }
    muts k = 0
    muts count = 0
    while (k < p_trimmed.len()) {
        lt c = p_trimmed[k]
        if (c == marker) { count = count + 1 }
        else if (c != " ") { ret false }
        k = k + 1
    }
    ret count >= 3
}

// List marker at the start of a trimmed line: [kind, text_start, label].
// kind 0 none, 1 bullet, 2 ordered.
fn list_marker(p_trimmed: string): array {
    if (p_trimmed.len() < 2) { ret [0, 0, ""] }
    lt first = p_trimmed[0]
    if ((first == "-" || first == "*" || first == "+") && p_trimmed[1] == " ") { ret [1, 2, ""] }
    muts digits = 0
    lt total = p_trimmed.len()
    while (digits < total && gs_string_contains(DIGITS, p_trimmed[digits]) == 1) { digits = digits + 1 }
    if (digits > 0 && digits < 10 && digits + 1 < total && (p_trimmed[digits] == "." || p_trimmed[digits] == ")") && p_trimmed[digits + 1] == " ") {
        ret [2, digits + 2, slice_bytes(p_trimmed, 0, digits) + "."]
    }
    ret [0, 0, ""]
}

fn emit_heading(p_level: int, p_text: string, p_width: int) {
    inline_tokens(p_text, 1 + 16 * 3)
    add_blank()
    if (p_level == 1) {
        // Underline h1 with a double rule.
        emit_tokens("", 0, p_width)
        add_line(styled(repeat_glyph("═", p_width), 4 * 16 + 0))
    } else if (p_level == 2) {
        emit_tokens("", 0, p_width)
        add_line(styled(repeat_glyph("─", p_width), 4 * 16))
    } else if (p_level == 3) {
        emit_tokens(styled("▍ ", 16 * 3), 2, p_width)
    } else {
        emit_tokens("", 0, p_width)
    }
}

fn emit_list_item(p_indent: int, p_marker: array, p_text: string, p_width: int) {
    muts level = p_indent / 2
    if (level > 4) { level = 4 }
    lt pad_cells = level * 2
    muts label = "•"
    if (level == 1) { label = "◦" }
    if (level >= 2) { label = "▪" }
    muts body = p_text
    muts label_style = 16 * 3
    if (p_marker[0] == 2) { label = p_marker[2] }
    if (starts(body, "[ ] ")) {
        label = "☐"
        body = tail_bytes(body, 4)
    } else if (starts(body, "[x] ") || starts(body, "[X] ")) {
        label = "☑"
        label_style = 16 * 5
        body = tail_bytes(body, 4)
    }
    lt head = spaces(pad_cells) + styled(label, label_style) + " "
    lt head_cells = pad_cells + cells_of(label) + 1
    inline_tokens(body, 0)
    emit_tokens(head, head_cells, p_width)
}

fn emit_quote(p_text: string, p_width: int) {
    inline_tokens(p_text, 4 + 16 * 4)
    add_blank()
    emit_tokens(styled("▎ ", 16 * 4), 2, p_width)
}

fn emit_code_line(p_line: string, p_width: int) {
    lt fitted = measure::fit_text(p_line, p_width - 2)
    add_line(styled("│ ", 16 * 4) + styled(fitted[0], 16))
}

// ---- Tables ---------------------------------------------------------------------------------

muts tb_cells = []

fn strip_inline(p_text: string): string {
    muts out = gs_string_replace_all(p_text, "**", "", 1)
    out = gs_string_replace_all(out, "`", "", 1)
    out = gs_string_replace_all(out, "__", "", 1)
    ret gs_string_trim(out)
}

// Appends the cells of one table row to tb_cells; returns how many it found.
fn split_row(p_line: string): int {
    muts body = gs_string_trim(p_line)
    if (starts(body, "|")) { body = tail_bytes(body, 1) }
    if (gs_string_ends(body, "|") == 1) { body = slice_bytes(body, 0, body.len() - 1) }
    muts count = 0
    muts start = 0
    muts k = 0
    lt total = body.len()
    while (k <= total) {
        if (k == total || (body[k] == "|" && (k == 0 || body[k - 1] != "\\"))) {
            tb_cells = tb_cells.push(strip_inline(slice_bytes(body, start, k)))
            count = count + 1
            start = k + 1
        }
        k = k + 1
    }
    ret count
}

fn is_table_separator(p_line: string): bool {
    lt trimmed = gs_string_trim(p_line)
    if (gs_string_contains(trimmed, "-") != 1) { ret false }
    if (gs_string_contains(trimmed, "|") != 1) { ret false }
    muts k = 0
    while (k < trimmed.len()) {
        lt c = trimmed[k]
        if (c != "|" && c != "-" && c != ":" && c != " ") { ret false }
        k = k + 1
    }
    ret true
}

fn table_border(p_left: string, p_mid: string, p_right: string, p_widths: array): string {
    muts out = p_left
    muts c = 0
    while (c < p_widths.len()) {
        out = out + repeat_glyph("─", p_widths[c] + 2)
        if (c < p_widths.len() - 1) { out = out + p_mid }
        c = c + 1
    }
    ret styled(out + p_right, 16 * 4)
}

fn emit_table(p_lines: array, p_from: int, p_to: int, p_width: int) {
    tb_cells = []
    muts rows = 0
    muts columns = 0
    muts r = p_from
    while (r < p_to) {
        if (!is_table_separator(p_lines[r])) {
            lt found = split_row(p_lines[r])
            if (found > columns) { columns = found }
            rows = rows + 1
        }
        r = r + 1
    }
    if (columns == 0 || rows == 0) { ret }
    // Rows can have fewer cells than the header: pad the flat table to a full grid.
    muts grid = []
    muts row_index = 0
    muts cursor = 0
    muts rr = p_from
    while (rr < p_to) {
        if (!is_table_separator(p_lines[rr])) {
            tb_cells = []
            lt found_now = split_row(p_lines[rr])
            muts col = 0
            while (col < columns) {
                if (col < found_now) { grid = grid.push(tb_cells[col]) } else { grid = grid.push("") }
                col = col + 1
            }
            row_index = row_index + 1
        }
        rr = rr + 1
    }
    muts widths = []
    muts c = 0
    while (c < columns) {
        muts widest = 1
        muts rw = 0
        while (rw < rows) {
            lt w = cells_of(grid[rw * columns + c])
            if (w > widest) { widest = w }
            rw = rw + 1
        }
        widths = widths.push(widest)
        c = c + 1
    }
    // Shrink the widest columns until the table fits.
    muts total_width = columns * 3 + 1
    muts k = 0
    while (k < columns) {
        total_width = total_width + widths[k]
        k = k + 1
    }
    muts guard = 0
    while (total_width > p_width && guard < 400) {
        muts widest_index = 0
        muts m = 1
        while (m < columns) {
            if (widths[m] > widths[widest_index]) { widest_index = m }
            m = m + 1
        }
        if (widths[widest_index] <= 3) { break }
        widths[widest_index] = widths[widest_index] - 1
        total_width = total_width - 1
        guard = guard + 1
    }
    add_blank()
    add_line(table_border("┌", "┬", "┐", widths))
    muts rw2 = 0
    while (rw2 < rows) {
        muts line = styled("│", 16 * 4)
        muts cc = 0
        while (cc < columns) {
            lt fitted = measure::fit_text(grid[rw2 * columns + cc], widths[cc])
            muts cell_style = 0
            if (rw2 == 0) { cell_style = 1 + 16 * 3 }
            line = line + " " + styled(fitted[0], cell_style) + spaces(widths[cc] - fitted[1]) + " " + styled("│", 16 * 4)
            cc = cc + 1
        }
        add_line(line)
        if (rw2 == 0) { add_line(table_border("├", "┼", "┤", widths)) }
        rw2 = rw2 + 1
    }
    add_line(table_border("└", "┴", "┘", widths))
}

// ---- Entry point ---------------------------------------------------------------------------------

fn split_lines(p_text: string): array {
    muts found = []
    lt total = p_text.len()
    muts start = 0
    muts k = 0
    while (k <= total) {
        if (k == total || p_text[k] == "\n") {
            muts piece = slice_bytes(p_text, start, k)
            if (piece.len() > 0 && piece[piece.len() - 1] == "\r") { piece = slice_bytes(piece, 0, piece.len() - 1) }
            found = found.push(piece)
            start = k + 1
        }
        k = k + 1
    }
    ret found
}

pub fn render(p_text: string, p_width: int): array {
    md_lines = []
    para_text = ""
    muts width = p_width
    if (width < 8) { width = 8 }
    lt src = split_lines(p_text)
    lt total = src.len()
    muts in_code = false
    muts fence = ""
    muts i = 0
    while (i < total) {
        lt raw = src[i]
        lt trimmed = trim_left(raw)
        lt indent = leading_spaces(raw)
        if (in_code) {
            if (starts(trimmed, fence)) {
                in_code = false
                add_blank()
            } else {
                emit_code_line(raw, width)
            }
            i = i + 1
        } else if (starts(trimmed, "```") || starts(trimmed, "~~~")) {
            flush_paragraph(width)
            in_code = true
            fence = slice_bytes(trimmed, 0, 3)
            lt language = gs_string_trim(tail_bytes(trimmed, 3))
            add_blank()
            if (language != "") { add_line(styled("┌ " + language, 16 * 4)) }
            i = i + 1
        } else if (gs_string_trim(raw) == "") {
            flush_paragraph(width)
            i = i + 1
        } else if (heading_level(trimmed) > 0) {
            flush_paragraph(width)
            lt level = heading_level(trimmed)
            muts heading_text = gs_string_trim(tail_bytes(trimmed, level + 1))
            // Drop closing hashes: "## Title ##".
            while (gs_string_ends(heading_text, "#") == 1) { heading_text = gs_string_trim(slice_bytes(heading_text, 0, heading_text.len() - 1)) }
            emit_heading(level, heading_text, width)
            i = i + 1
        } else if (is_rule(trimmed)) {
            flush_paragraph(width)
            add_blank()
            add_line(styled(repeat_glyph("─", width), 16 * 4))
            i = i + 1
        } else if (starts(trimmed, ">")) {
            flush_paragraph(width)
            muts quote_text = ""
            muts j = i
            while (j < total && starts(trim_left(src[j]), ">")) {
                muts piece = trim_left(src[j])
                piece = tail_bytes(piece, 1)
                if (starts(piece, " ")) { piece = tail_bytes(piece, 1) }
                if (quote_text != "") { quote_text = quote_text + " " }
                quote_text = quote_text + piece
                j = j + 1
            }
            emit_quote(quote_text, width)
            i = j
        } else if (list_marker(trimmed)[0] > 0) {
            flush_paragraph(width)
            lt marker = list_marker(trimmed)
            muts item_text = tail_bytes(trimmed, marker[1])
            muts j2 = i + 1
            // Indented lines directly below belong to the same item.
            while (j2 < total && gs_string_trim(src[j2]) != "" && leading_spaces(src[j2]) > indent &&
                   list_marker(trim_left(src[j2]))[0] == 0) {
                item_text = item_text + " " + gs_string_trim(src[j2])
                j2 = j2 + 1
            }
            if (md_lines.len() > 0 && i > 0 && gs_string_trim(src[i - 1]) == "" && list_marker(trim_left(src[i - 1]))[0] == 0) { add_blank() }
            emit_list_item(indent, marker, item_text, width)
            i = j2
        } else if (gs_string_contains(raw, "|") == 1 && i + 1 < total && is_table_separator(src[i + 1])) {
            flush_paragraph(width)
            muts j3 = i + 2
            while (j3 < total && gs_string_contains(src[j3], "|") == 1 && gs_string_trim(src[j3]) != "") { j3 = j3 + 1 }
            emit_table(src, i, j3, width)
            i = j3
        } else {
            muts piece_text = gs_string_trim(raw)
            // Lines that are only an HTML tag add nothing in a terminal.
            if (starts(piece_text, "<") && gs_string_ends(piece_text, ">") == 1 && gs_string_count(piece_text, "<") == 1) {
                piece_text = ""
            }
            if (piece_text != "") {
                if (para_text != "") { para_text = para_text + " " }
                para_text = para_text + piece_text
            }
            i = i + 1
        }
    }
    flush_paragraph(width)
    // Trim trailing blank lines.
    while (md_lines.len() > 0 && md_lines[md_lines.len() - 1] == "") {
        muts shortened = []
        muts k = 0
        while (k < md_lines.len() - 1) {
            shortened = shortened.push(md_lines[k])
            k = k + 1
        }
        md_lines = shortened
    }
    ret md_lines
}

// Plain text of a rendered line (styles removed), handy for tests and search.
pub fn plain(p_line: string): string {
    muts out = ""
    muts k = 0
    lt total = p_line.len()
    while (k < total) {
        if (p_line[k] == "\033") {
            // Skip until the final byte of the SGR sequence.
            while (k < total && p_line[k] != "m") { k = k + 1 }
            k = k + 1
        } else {
            out = out + p_line[k]
            k = k + 1
        }
    }
    ret out
}
