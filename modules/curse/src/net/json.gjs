// A small JSON parser in pure Goscript, built for Curse apps that talk to HTTP APIs.
//
// parse() loads one document into flat module-level arrays (Goscript cannot build nested
// arrays at run time), then get/count/values answer path queries such as
// "items.0.owner.login". Only one document is loaded at a time: read what you need before
// parsing the next response.
//
// gs_json_get from the runtime is not enough here: it finds a key anywhere in the text and
// cuts objects and arrays at the first closing brace.

muts j_type = []
muts j_key = []
muts j_val = []
muts j_parent = []
muts j_first = []
muts j_last = []
muts j_next = []
muts j_count = 0
muts j_src = ""
muts j_pos = 0
muts j_len = 0
muts j_error = ""

lt HEX = "0123456789abcdef"

fn num(p_value: int): string { ret "" + p_value }

pub fn last_error(): string { ret j_error }

fn hex_digit(p_char: string): int {
    muts k = 0
    while (k < 16) {
        if (HEX[k] == p_char) { ret k }
        k = k + 1
    }
    ret -1
}

fn add_node(p_parent: int, p_kind: int, p_key: string, p_value: string): int {
    lt index = j_count
    j_count = j_count + 1
    j_type = j_type.push(p_kind)
    j_key = j_key.push(p_key)
    j_val = j_val.push(p_value)
    j_parent = j_parent.push(p_parent)
    j_first = j_first.push(-1)
    j_last = j_last.push(-1)
    j_next = j_next.push(-1)
    if (p_parent >= 0) {
        if (j_last[p_parent] >= 0) { j_next[j_last[p_parent]] = index }
        else { j_first[p_parent] = index }
        j_last[p_parent] = index
    }
    ret index
}

fn skip_space() {
    while (j_pos < j_len) {
        lt c = j_src[j_pos]
        if (c == " " || c == "\n" || c == "\r" || c == "\t") { j_pos = j_pos + 1 }
        else { break }
    }
}

fn fail(p_message: string): bool {
    if (j_error == "") { j_error = p_message + " at byte " + num(j_pos) }
    ret false
}

lt B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

// Builds a string from raw byte values (Goscript has no chr()): encode them as base64
// and let the runtime decode it.
fn bytes_string(p_bytes: array): string {
    muts encoded = ""
    muts at = 0
    lt total = p_bytes.len()
    while (at < total) {
        lt left = total - at
        muts packed = p_bytes[at] * 65536
        if (left > 1) { packed = packed + p_bytes[at + 1] * 256 }
        if (left > 2) { packed = packed + p_bytes[at + 2] }
        encoded = encoded + B64[(packed / 262144) % 64] + B64[(packed / 4096) % 64]
        if (left > 1) { encoded = encoded + B64[(packed / 64) % 64] } else { encoded = encoded + "=" }
        if (left > 2) { encoded = encoded + B64[packed % 64] } else { encoded = encoded + "=" }
        at = at + 3
    }
    ret gs_base64_decode(encoded)
}

// UTF-8 text of a code point.
fn utf8_of(p_code: int): string {
    if (p_code < 128) { ret bytes_string([p_code]) }
    if (p_code < 2048) { ret bytes_string([192 + p_code / 64, 128 + p_code % 64]) }
    if (p_code < 65536) {
        ret bytes_string([224 + p_code / 4096, 128 + (p_code / 64) % 64, 128 + p_code % 64])
    }
    ret bytes_string([240 + p_code / 262144, 128 + (p_code / 4096) % 64, 128 + (p_code / 64) % 64, 128 + p_code % 64])
}

fn hex4(p_text: string, p_at: int): int {
    muts total = 0
    muts k = 0
    while (k < 4) {
        lt d = hex_digit(gs_string_lower(p_text[p_at + k], 0))
        if (d < 0) { ret -1 }
        total = total * 16 + d
        k = k + 1
    }
    ret total
}

fn unescape(p_raw: string): string {
    muts out = ""
    muts i = 0
    lt total = p_raw.len()
    while (i < total) {
        lt c = p_raw[i]
        if (c != "\\") {
            out = out + c
            i = i + 1
        } else {
            lt e = p_raw[i + 1]
            i = i + 2
            if (e == "n") { out = out + "\n" }
            else if (e == "t") { out = out + "\t" }
            else if (e == "r") { out = out + "\r" }
            else if (e == "b" || e == "f") { out = out + " " }
            else if (e == "u") {
                muts code = hex4(p_raw, i)
                i = i + 4
                if (code >= 55296 && code < 56320 && i + 5 < total && p_raw[i] == "\\" && p_raw[i + 1] == "u") {
                    lt low = hex4(p_raw, i + 2)
                    if (low >= 56320 && low < 57344) {
                        code = 65536 + (code - 55296) * 1024 + (low - 56320)
                        i = i + 6
                    }
                }
                if (code >= 0) { out = out + utf8_of(code) }
            } else { out = out + e }
        }
    }
    ret out
}

// Reads a string starting at the opening quote; returns its decoded value in j_str.
muts j_str = ""

fn read_string(): bool {
    j_pos = j_pos + 1
    lt start = j_pos
    muts has_escape = false
    while (j_pos < j_len) {
        lt c = j_src[j_pos]
        if (c == "\"") { break }
        if (c == "\\") {
            has_escape = true
            j_pos = j_pos + 1
        }
        j_pos = j_pos + 1
    }
    if (j_pos >= j_len) { ret fail("unterminated string") }
    muts raw = ""
    if (j_pos > start) { raw = gs_string_slice(j_src, num(start + 1), num(j_pos)) }
    j_pos = j_pos + 1
    if (has_escape) { j_str = unescape(raw) } else { j_str = raw }
    ret true
}

fn is_delimiter(p_char: string): bool {
    ret p_char == "," || p_char == "]" || p_char == "}" || p_char == " " || p_char == "\n" || p_char == "\r" || p_char == "\t"
}

fn parse_value(p_parent: int, p_key: string, p_depth: int): bool {
    if (p_depth > 64) { ret fail("nesting too deep") }
    skip_space()
    if (j_pos >= j_len) { ret fail("unexpected end") }
    lt c = j_src[j_pos]
    if (c == "{") {
        lt object_node = add_node(p_parent, 0, p_key, "")
        j_pos = j_pos + 1
        skip_space()
        if (j_pos < j_len && j_src[j_pos] == "}") {
            j_pos = j_pos + 1
            ret true
        }
        muts running = true
        while (running) {
            skip_space()
            if (j_pos >= j_len || j_src[j_pos] != "\"") { ret fail("expected key") }
            if (!read_string()) { ret false }
            lt member = j_str
            skip_space()
            if (j_pos >= j_len || j_src[j_pos] != ":") { ret fail("expected colon") }
            j_pos = j_pos + 1
            if (!parse_value(object_node, member, p_depth + 1)) { ret false }
            skip_space()
            if (j_pos >= j_len) { ret fail("unterminated object") }
            if (j_src[j_pos] == ",") { j_pos = j_pos + 1 }
            else if (j_src[j_pos] == "}") {
                j_pos = j_pos + 1
                running = false
            } else { ret fail("expected comma or brace") }
        }
        ret true
    }
    if (c == "[") {
        lt array_node = add_node(p_parent, 1, p_key, "")
        j_pos = j_pos + 1
        skip_space()
        if (j_pos < j_len && j_src[j_pos] == "]") {
            j_pos = j_pos + 1
            ret true
        }
        muts index = 0
        muts running_array = true
        while (running_array) {
            if (!parse_value(array_node, num(index), p_depth + 1)) { ret false }
            index = index + 1
            skip_space()
            if (j_pos >= j_len) { ret fail("unterminated array") }
            if (j_src[j_pos] == ",") { j_pos = j_pos + 1 }
            else if (j_src[j_pos] == "]") {
                j_pos = j_pos + 1
                running_array = false
            } else { ret fail("expected comma or bracket") }
        }
        ret true
    }
    if (c == "\"") {
        if (!read_string()) { ret false }
        add_node(p_parent, 2, p_key, j_str)
        ret true
    }
    lt start = j_pos
    while (j_pos < j_len && !is_delimiter(j_src[j_pos])) { j_pos = j_pos + 1 }
    if (j_pos == start) { ret fail("unexpected character") }
    lt word = gs_string_slice(j_src, num(start + 1), num(j_pos))
    if (word == "true" || word == "false") {
        add_node(p_parent, 4, p_key, word)
        ret true
    }
    if (word == "null") {
        add_node(p_parent, 5, p_key, "")
        ret true
    }
    if (gs_is_integer_text(word) == 1 || gs_is_float_text(word) == 1 || gs_string_contains(word, "e") == 1 || gs_string_contains(word, "E") == 1) {
        add_node(p_parent, 3, p_key, word)
        ret true
    }
    ret fail("bad token " + word)
}

fn reset() {
    j_type = []
    j_key = []
    j_val = []
    j_parent = []
    j_first = []
    j_last = []
    j_next = []
    j_count = 0
    j_error = ""
    j_pos = 0
}

// Loads a document. Returns false (and sets last_error) if it is not valid JSON.
pub fn parse(p_text: string): bool {
    reset()
    j_src = p_text
    j_len = p_text.len()
    if (j_len == 0) { ret fail("empty document") }
    if (!parse_value(-1, "", 0)) {
        j_src = ""
        ret false
    }
    skip_space()
    j_src = ""
    if (j_pos < j_len) { ret fail("trailing characters") }
    ret true
}

fn child_named(p_node: int, p_key: string): int {
    muts c = j_first[p_node]
    while (c >= 0) {
        if (j_key[c] == p_key) { ret c }
        c = j_next[c]
    }
    ret -1
}

// Resolves "a.b.0.c" (empty path = the document root). Returns a node index or -1.
pub fn node(p_path: string): int {
    if (j_count == 0) { ret -1 }
    if (p_path == "") { ret 0 }
    muts current = 0
    muts start = 0
    lt total = p_path.len()
    muts k = 0
    while (k <= total) {
        if (k == total || p_path[k] == ".") {
            lt segment = slice_path(p_path, start, k)
            current = child_named(current, segment)
            if (current < 0) { ret -1 }
            start = k + 1
        }
        k = k + 1
    }
    ret current
}

fn slice_path(p_path: string, p_from: int, p_to: int): string {
    if (p_to <= p_from) { ret "" }
    ret gs_string_slice(p_path, num(p_from + 1), num(p_to))
}

pub fn has(p_path: string): bool { ret node(p_path) >= 0 }

// "object", "array", "string", "number", "bool", "null" or "" when missing.
pub fn type_of(p_path: string): string {
    lt target = node(p_path)
    if (target < 0) { ret "" }
    lt kind = j_type[target]
    if (kind == 0) { ret "object" }
    if (kind == 1) { ret "array" }
    if (kind == 2) { ret "string" }
    if (kind == 3) { ret "number" }
    if (kind == 4) { ret "bool" }
    ret "null"
}

// Scalar value as text ("" for objects, arrays, null and missing paths).
pub fn get(p_path: string): string {
    lt target = node(p_path)
    if (target < 0) { ret "" }
    ret j_val[target]
}

pub fn get_or(p_path: string, p_default: string): string {
    lt target = node(p_path)
    if (target < 0 || j_type[target] == 5) { ret p_default }
    ret j_val[target]
}

// Integer value of a number node (decimals are cut; anything else gives 0).
pub fn get_int(p_path: string): int {
    lt text_value = get(p_path)
    lt total = text_value.len()
    if (total == 0) { ret 0 }
    muts at = 0
    muts sign = 1
    if (text_value[0] == "-") {
        sign = -1
        at = 1
    }
    muts result = 0
    while (at < total) {
        lt d = hex_digit(text_value[at])
        if (d < 0 || d > 9) { break }
        result = result * 10 + d
        at = at + 1
    }
    ret sign * result
}

pub fn get_bool(p_path: string): bool { ret get(p_path) == "true" }

// Number of members of an object or elements of an array.
pub fn count(p_path: string): int {
    lt target = node(p_path)
    if (target < 0) { ret 0 }
    muts total = 0
    muts c = j_first[target]
    while (c >= 0) {
        total = total + 1
        c = j_next[c]
    }
    ret total
}

// Keys of an object (or indexes of an array) in document order.
pub fn keys(p_path: string): array {
    muts found = []
    lt target = node(p_path)
    if (target < 0) { ret found }
    muts c = j_first[target]
    while (c >= 0) {
        found = found.push(j_key[c])
        c = j_next[c]
    }
    ret found
}

// For an array of objects: the string at p_field of every element, in one pass.
// An empty p_field returns the elements themselves (an array of scalars).
pub fn values(p_path: string, p_field: string): array {
    muts found = []
    lt target = node(p_path)
    if (target < 0) { ret found }
    muts c = j_first[target]
    while (c >= 0) {
        muts source = c
        if (p_field != "") { source = walk(c, p_field) }
        if (source < 0) { found = found.push("") }
        else { found = found.push(j_val[source]) }
        c = j_next[c]
    }
    ret found
}

// Resolves a dotted path starting below a node.
fn walk(p_from: int, p_path: string): int {
    muts current = p_from
    muts start = 0
    lt total = p_path.len()
    muts k = 0
    while (k <= total) {
        if (k == total || p_path[k] == ".") {
            current = child_named(current, slice_path(p_path, start, k))
            if (current < 0) { ret -1 }
            start = k + 1
        }
        k = k + 1
    }
    ret current
}

pub fn node_count(): int { ret j_count }

// ---- Writing JSON ----------------------------------------------------------------

// Quotes and escapes a string for use inside a JSON document.
pub fn quote(p_text: string): string {
    muts out = gs_string_replace_all(p_text, "\\", "\\\\", 1)
    out = gs_string_replace_all(out, "\"", "\\\"", 1)
    out = gs_string_replace_all(out, "\n", "\\n", 1)
    out = gs_string_replace_all(out, "\r", "\\r", 1)
    out = gs_string_replace_all(out, "\t", "\\t", 1)
    ret "\"" + out + "\""
}
