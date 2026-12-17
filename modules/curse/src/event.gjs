import .terminal as terminal

// Event arrays are always [type, key_code, width, height, text].
//   key      [key, code, 0, 0, text]          text is the printable character, if any
//   mouse    [mouse, button, x, y, kind]      kind: press | release | drag | wheel
//   resize   [resize, 0, width, height, ""]
//   timeout  [timeout, 0, 0, 0, ""]           nothing happened during the poll
//   quit     [quit, 3, 0, 0, ""]              Ctrl+C
//   closed   [closed, 0, 0, 0, ""]            input stream ended
//   unknown  [unknown, 0, 0, 0, ""]           an escape sequence Curse does not decode
// The framework adds two more types, see ui.gjs:
//   action   [action, payload, 0, 0, id]
//   change   [change, payload, 0, 0, id]
//   start    [start, 0, width, height, ""]   sent once after the interface is loaded

lt KEY_UP = 1001
lt KEY_DOWN = 1002
lt KEY_RIGHT = 1003
lt KEY_LEFT = 1004
lt KEY_HOME = 1005
lt KEY_END = 1006
lt KEY_DELETE = 1007
lt KEY_PAGE_UP = 1008
lt KEY_PAGE_DOWN = 1009
lt KEY_BACKTAB = 1010
lt KEY_INSERT = 1011
// F1..F12 are 1101..1112.
lt KEY_F1 = 1101

lt PRINTABLE = " !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
lt DIGITS = "0123456789"

muts previous_width = 0
muts previous_height = 0
// A byte read after ESC that was not part of a sequence; replayed by the next poll.
muts pending_byte = -2

fn event(p_type: string, p_key_code: int, p_width: int, p_height: int): array {
    ret [p_type, p_key_code, p_width, p_height, ""]
}

fn key_event(p_key_code: int): array {
    lt result = event("key", p_key_code, 0, 0)
    if (p_key_code >= 32 && p_key_code <= 126) {
        result[4] = PRINTABLE[p_key_code - 32]
    }
    ret result
}

fn digit_value(p_char: string): int {
    muts position = 0
    while (position < 10) {
        if (DIGITS[position] == p_char) { ret position }
        position = position + 1
    }
    ret -1
}

// "1;5" -> [1, 5]; a missing number is 0. A leading "<" or "?" marker is skipped.
pub fn parse_params(p_params: string): array {
    muts numbers = []
    muts current = 0
    muts index = 0
    lt total = p_params.len()
    while (index < total) {
        lt glyph = p_params[index]
        lt digit = digit_value(glyph)
        if (digit >= 0) {
            current = current * 10 + digit
        } else if (glyph == ";") {
            numbers = numbers.push(current)
            current = 0
        }
        index = index + 1
    }
    numbers = numbers.push(current)
    ret numbers
}

fn function_key(p_number: int): int {
    if (p_number >= 11 && p_number <= 15) { ret KEY_F1 + (p_number - 11) }
    if (p_number >= 17 && p_number <= 21) { ret KEY_F1 + 5 + (p_number - 17) }
    if (p_number >= 23 && p_number <= 24) { ret KEY_F1 + 10 + (p_number - 23) }
    ret -1
}

fn mouse_event(p_params: string, p_final: int): array {
    lt numbers = parse_params(p_params)
    if (numbers.len() < 3) { ret event("unknown", 0, 0, 0) }
    lt code = numbers[0]
    muts column = numbers[1] - 1
    muts row = numbers[2] - 1
    if (column < 0) { column = 0 }
    if (row < 0) { row = 0 }
    muts kind = "press"
    if (p_final == 109) { kind = "release" }
    muts button = code % 4
    if (code >= 64) {
        kind = "wheel"
        button = 64 + (code % 2)
    } else if ((code / 32) % 2 == 1) {
        kind = "drag"
    }
    lt result = event("mouse", button, column, row)
    result[4] = kind
    ret result
}

// Decodes the body of a CSI sequence (ESC [ params final). Pure: easy to test.
pub fn parse_csi(p_params: string, p_final: int): array {
    if (p_final == 77 || p_final == 109) {
        if (p_params.len() > 0 && p_params[0] == "<") { ret mouse_event(p_params, p_final) }
        ret event("unknown", 0, 0, 0)
    }
    if (p_final == 65) { ret key_event(KEY_UP) }
    if (p_final == 66) { ret key_event(KEY_DOWN) }
    if (p_final == 67) { ret key_event(KEY_RIGHT) }
    if (p_final == 68) { ret key_event(KEY_LEFT) }
    if (p_final == 72) { ret key_event(KEY_HOME) }
    if (p_final == 70) { ret key_event(KEY_END) }
    if (p_final == 90) { ret key_event(KEY_BACKTAB) }
    if (p_final == 126) {
        lt numbers = parse_params(p_params)
        lt first = numbers[0]
        if (first == 1 || first == 7) { ret key_event(KEY_HOME) }
        if (first == 4 || first == 8) { ret key_event(KEY_END) }
        if (first == 2) { ret key_event(KEY_INSERT) }
        if (first == 3) { ret key_event(KEY_DELETE) }
        if (first == 5) { ret key_event(KEY_PAGE_UP) }
        if (first == 6) { ret key_event(KEY_PAGE_DOWN) }
        lt function_code = function_key(first)
        if (function_code > 0) { ret key_event(function_code) }
    }
    ret event("unknown", 0, 0, 0)
}

// ESC O P..S is F1..F4 on many terminals; ESC O A..D is arrows in application mode.
pub fn parse_ss3(p_final: int): array {
    if (p_final == 80) { ret key_event(KEY_F1) }
    if (p_final == 81) { ret key_event(KEY_F1 + 1) }
    if (p_final == 82) { ret key_event(KEY_F1 + 2) }
    if (p_final == 83) { ret key_event(KEY_F1 + 3) }
    if (p_final == 65) { ret key_event(KEY_UP) }
    if (p_final == 66) { ret key_event(KEY_DOWN) }
    if (p_final == 67) { ret key_event(KEY_RIGHT) }
    if (p_final == 68) { ret key_event(KEY_LEFT) }
    if (p_final == 72) { ret key_event(KEY_HOME) }
    if (p_final == 70) { ret key_event(KEY_END) }
    ret event("unknown", 0, 0, 0)
}

fn decode_escape(p_timeout_ms: int): array {
    lt second = terminal::read_byte(p_timeout_ms)
    if (second == 79) { ret parse_ss3(terminal::read_byte(p_timeout_ms)) }
    if (second != 91) {
        // A lone ESC, or ESC followed by another key (Alt+key): keep that byte.
        if (second >= 0) { pending_byte = second }
        ret key_event(27)
    }
    muts params = ""
    muts next = terminal::read_byte(p_timeout_ms)
    muts guard = 0
    while (next >= 32 && next <= 63 && guard < 32) {
        params = params + PRINTABLE[next - 32]
        next = terminal::read_byte(p_timeout_ms)
        guard = guard + 1
    }
    if (next < 64) { ret event("unknown", 0, 0, 0) }
    ret parse_csi(params, next)
}

pub fn decode_byte(p_key_code: int, p_timeout_ms: int): array {
    if (p_key_code == 27) { ret decode_escape(p_timeout_ms) }
    if (p_key_code == -1) { ret event("timeout", 0, 0, 0) }
    if (p_key_code < -1) { ret event("closed", 0, 0, 0) }
    if (p_key_code == 3) { ret event("quit", p_key_code, 0, 0) }
    // Terminals send 10 for Enter in some modes; normalise it to 13.
    if (p_key_code == 10) { ret key_event(13) }
    ret key_event(p_key_code)
}

pub fn poll(p_timeout_ms: int): array {
    lt current_width = terminal::width()
    lt current_height = terminal::height()
    lt resized = terminal::take_resize()
    if (previous_width == 0 || previous_height == 0) {
        previous_width = current_width
        previous_height = current_height
        ret event("resize", 0, current_width, current_height)
    }
    if (resized || current_width != previous_width || current_height != previous_height) {
        previous_width = current_width
        previous_height = current_height
        ret event("resize", 0, current_width, current_height)
    }
    muts input_code = -1
    if (pending_byte >= 0) {
        input_code = pending_byte
        pending_byte = -2
    } else {
        input_code = terminal::read_byte(p_timeout_ms)
    }
    if (input_code >= 128) {
        lt character = terminal::read_utf8_char(input_code, p_timeout_ms)
        lt result = key_event(input_code)
        result[4] = character
        ret result
    }
    ret decode_byte(input_code, p_timeout_ms)
}
