// Terminal text measurement shared by the engines.
import .terminal as terminal

fn num(p_value: int): string { ret "" + p_value }

// Cuts text to at most max_width terminal cells. Returns [text, used_cells].
pub fn fit_text(text: string, max_width: int): array {
    if (max_width <= 0) { ret ["", 0] }
    muts output = ""
    muts column = 0
    muts byte_offset = 0
    muts join_next = false
    lt byte_count = text.len()
    while (byte_offset < byte_count) {
        lt glyph_length = terminal::utf8_length(text, byte_offset)
        if (glyph_length < 1) { break }
        lt glyph = gs_string_slice(text, num(byte_offset + 1), num(byte_offset + glyph_length))
        lt glyph_width = terminal::cell_width(text, byte_offset)
        if (glyph_width == 0) {
            output = output + glyph
            if (glyph == "‍") { join_next = true }
        } else if (join_next) {
            output = output + glyph
            join_next = false
        } else {
            if (column + glyph_width > max_width) { break }
            output = output + glyph
            column = column + glyph_width
        }
        byte_offset = byte_offset + glyph_length
    }
    ret [output, column]
}

