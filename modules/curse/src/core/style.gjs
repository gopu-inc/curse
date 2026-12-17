// Curse styles: colors, text attributes, truecolor and themes.
//
// A color is an int:
//   -1            terminal default
//   0 .. 15       the 16 ANSI colors
//   16 .. 255     the xterm 256-color palette
//   >= 16777216   24-bit color, build it with rgb(r, g, b)
// Attributes are a bit mask: bold 1, dim 2, italic 4, underline 8, reverse 16.
// Parameters use a p_ prefix: Goscript leaks parameter names into the module
// scope, so a parameter named like a function would corrupt that function.

lt RGB_BASE = 16777216

muts truecolor_enabled = true
muts theme_name = "dark"

pub fn bold(): int { ret 1 }
pub fn dim(): int { ret 2 }
pub fn italic(): int { ret 4 }
pub fn underline(): int { ret 8 }
pub fn reverse(): int { ret 16 }

// Sentinel used by widget styles: keep the theme's value for this field.
pub fn unset(): int { ret -2 }

fn number(p_value: int): string { ret "" + p_value }

fn clamp_channel(p_value: int): int {
    if (p_value < 0) { ret 0 }
    if (p_value > 255) { ret 255 }
    ret p_value
}

pub fn rgb(p_red: int, p_green: int, p_blue: int): int {
    ret RGB_BASE + clamp_channel(p_red) * 65536 + clamp_channel(p_green) * 256 + clamp_channel(p_blue)
}

pub fn set_truecolor(p_enabled: bool) { truecolor_enabled = p_enabled }
pub fn truecolor(): bool { ret truecolor_enabled }

// Nearest xterm-256 color for an rgb() value (used without truecolor support).
pub fn quantize(p_color: int): int {
    if (p_color < RGB_BASE) { ret p_color }
    lt packed = p_color - RGB_BASE
    lt red = packed / 65536
    lt green = (packed / 256) % 256
    lt blue = packed % 256
    ret 16 + 36 * ((red * 5 + 127) / 255) + 6 * ((green * 5 + 127) / 255) + ((blue * 5 + 127) / 255)
}

pub fn color_code(p_color: int, p_foreground: bool): string {
    if (p_color < 0) {
        if (p_foreground) { ret "39" }
        ret "49"
    }
    if (p_color < 8) {
        if (p_foreground) { ret number(30 + p_color) }
        ret number(40 + p_color)
    }
    if (p_color < 16) {
        if (p_foreground) { ret number(90 + p_color - 8) }
        ret number(100 + p_color - 8)
    }
    if (p_color >= RGB_BASE) {
        if (!truecolor_enabled) {
            lt nearest = quantize(p_color)
            if (p_foreground) { ret "38;5;" + number(nearest) }
            ret "48;5;" + number(nearest)
        }
        lt packed = p_color - RGB_BASE
        lt channels = number(packed / 65536) + ";" + number((packed / 256) % 256) + ";" + number(packed % 256)
        if (p_foreground) { ret "38;2;" + channels }
        ret "48;2;" + channels
    }
    if (p_foreground) { ret "38;5;" + number(p_color) }
    ret "48;5;" + number(p_color)
}

fn has_attr(p_attributes: int, p_bit: int): bool {
    ret (p_attributes / p_bit) % 2 == 1
}

// Full SGR sequence that resets, then applies attributes and both colors.
pub fn sgr(p_foreground: int, p_background: int, p_attributes: int): string {
    muts code = "\033[0"
    if (p_attributes > 0) {
        if (has_attr(p_attributes, 1)) { code = code + ";1" }
        if (has_attr(p_attributes, 2)) { code = code + ";2" }
        if (has_attr(p_attributes, 4)) { code = code + ";3" }
        if (has_attr(p_attributes, 8)) { code = code + ";4" }
        if (has_attr(p_attributes, 16)) { code = code + ";7" }
    }
    code = code + ";" + color_code(p_foreground, true)
    code = code + ";" + color_code(p_background, false) + "m"
    ret code
}

// ---- Color tools ---------------------------------------------------------

lt HEX_DIGITS = "0123456789abcdef"

fn hex_value(p_char: string): int {
    muts position = 0
    while (position < 16) {
        if (HEX_DIGITS[position] == p_char) { ret position }
        position = position + 1
    }
    ret -1
}

// "#ff8800", "ff8800" or "#f80" -> rgb color; -1 (terminal default) if invalid.
pub fn hex(p_text: string): int {
    muts digits = gs_string_lower(p_text, 0)
    if (digits.len() > 0 && digits[0] == "#") { digits = gs_string_slice(digits, "2", "" + digits.len()) }
    muts expanded = ""
    if (digits.len() == 3) {
        muts k = 0
        while (k < 3) {
            expanded = expanded + digits[k] + digits[k]
            k = k + 1
        }
    } else if (digits.len() == 6) {
        expanded = digits
    } else {
        ret -1
    }
    muts channels = [0, 0, 0]
    muts c = 0
    while (c < 3) {
        lt high = hex_value(expanded[c * 2])
        lt low = hex_value(expanded[c * 2 + 1])
        if (high < 0 || low < 0) { ret -1 }
        channels[c] = high * 16 + low
        c = c + 1
    }
    ret rgb(channels[0], channels[1], channels[2])
}

// A few readable names (case-insensitive). Unknown names give -1.
pub fn named(p_name: string): int {
    lt key = gs_string_lower(p_name, 0)
    if (key == "default" || key == "none") { ret -1 }
    if (key == "black") { ret 0 }
    if (key == "red") { ret 1 }
    if (key == "green") { ret 2 }
    if (key == "yellow") { ret 3 }
    if (key == "blue") { ret 4 }
    if (key == "magenta") { ret 5 }
    if (key == "cyan") { ret 6 }
    if (key == "white") { ret 7 }
    if (key == "gray" || key == "grey") { ret rgb(128, 128, 128) }
    if (key == "orange") { ret rgb(255, 140, 0) }
    if (key == "amber") { ret rgb(255, 191, 0) }
    if (key == "pink") { ret rgb(255, 105, 180) }
    if (key == "purple") { ret rgb(160, 90, 220) }
    if (key == "teal") { ret rgb(0, 160, 160) }
    if (key == "lime") { ret rgb(160, 230, 40) }
    if (key == "gold") { ret rgb(255, 215, 0) }
    if (key == "navy") { ret rgb(10, 30, 110) }
    if (key == "brown") { ret rgb(150, 90, 50) }
    ret hex(p_name)
}

// Packed 0xRRGGBB value (0..16777215) of any color, for arithmetic.
pub fn to_rgb(p_color: int): int {
    if (p_color >= RGB_BASE) { ret p_color - RGB_BASE }
    if (p_color < 0) { ret 0 }
    if (p_color < 16) {
        lt table = [0, 8388608, 32768, 8421376, 128, 8388736, 32896, 12632256,
                    8421504, 16711680, 65280, 16776960, 255, 16711935, 65535, 16777215]
        ret table[p_color]
    }
    if (p_color >= 232) {
        lt level = 8 + (p_color - 232) * 10
        ret level * 65536 + level * 256 + level
    }
    lt cube = p_color - 16
    lt red = cube / 36
    lt green = (cube / 6) % 6
    lt blue = cube % 6
    lt steps = [0, 95, 135, 175, 215, 255]
    ret steps[red] * 65536 + steps[green] * 256 + steps[blue]
}

pub fn red_of(p_color: int): int { ret to_rgb(p_color) / 65536 }
pub fn green_of(p_color: int): int { ret (to_rgb(p_color) / 256) % 256 }
pub fn blue_of(p_color: int): int { ret to_rgb(p_color) % 256 }

// Blend of two colors: percent 0 gives the first, 100 the second.
pub fn mix(p_first: int, p_second: int, p_percent: int): int {
    muts t = p_percent
    if (t < 0) { t = 0 }
    if (t > 100) { t = 100 }
    lt r = (red_of(p_first) * (100 - t) + red_of(p_second) * t) / 100
    lt g = (green_of(p_first) * (100 - t) + green_of(p_second) * t) / 100
    lt b = (blue_of(p_first) * (100 - t) + blue_of(p_second) * t) / 100
    ret rgb(r, g, b)
}

pub fn lighten(p_color: int, p_percent: int): int { ret mix(p_color, rgb(255, 255, 255), p_percent) }
pub fn darken(p_color: int, p_percent: int): int { ret mix(p_color, rgb(0, 0, 0), p_percent) }

// Black or white, whichever reads better on this background.
pub fn contrast(p_background: int): int {
    lt brightness = (red_of(p_background) * 299 + green_of(p_background) * 587 + blue_of(p_background) * 114) / 1000
    if (brightness > 140) { ret rgb(0, 0, 0) }
    ret rgb(255, 255, 255)
}

// ---- Themes: semantic roles, so widgets follow the theme ----
// Role order: accent, on_accent, muted, border, success, warning, danger, text.
pub fn role_accent(): int { ret 0 }
pub fn role_on_accent(): int { ret 1 }
pub fn role_muted(): int { ret 2 }
pub fn role_border(): int { ret 3 }
pub fn role_success(): int { ret 4 }
pub fn role_warning(): int { ret 5 }
pub fn role_danger(): int { ret 6 }
pub fn role_text(): int { ret 7 }

muts theme_colors = [6, 0, 8, 8, 2, 3, 1, -1]
// Themes registered with define_theme: names, and 8 colors each in one flat array.
muts custom_names = []
muts custom_colors = []

pub fn define_theme(p_name: string, p_accent: int, p_on_accent: int, p_muted: int, p_border: int,
                    p_success: int, p_warning: int, p_danger: int, p_text: int) {
    muts at = -1
    muts k = 0
    while (k < custom_names.len()) {
        if (custom_names[k] == p_name) { at = k }
        k = k + 1
    }
    if (at < 0) {
        custom_names = custom_names.push(p_name)
        custom_colors = custom_colors.push(p_accent)
        custom_colors = custom_colors.push(p_on_accent)
        custom_colors = custom_colors.push(p_muted)
        custom_colors = custom_colors.push(p_border)
        custom_colors = custom_colors.push(p_success)
        custom_colors = custom_colors.push(p_warning)
        custom_colors = custom_colors.push(p_danger)
        custom_colors = custom_colors.push(p_text)
        ret
    }
    lt base = at * 8
    custom_colors[base] = p_accent
    custom_colors[base + 1] = p_on_accent
    custom_colors[base + 2] = p_muted
    custom_colors[base + 3] = p_border
    custom_colors[base + 4] = p_success
    custom_colors[base + 5] = p_warning
    custom_colors[base + 6] = p_danger
    custom_colors[base + 7] = p_text
}

fn apply_theme(p_name: string, p_accent: int, p_on_accent: int, p_muted: int, p_border: int,
               p_success: int, p_warning: int, p_danger: int, p_text: int): bool {
    theme_colors = [p_accent, p_on_accent, p_muted, p_border, p_success, p_warning, p_danger, p_text]
    theme_name = p_name
    ret true
}

pub fn theme_names(): array {
    muts names = ["dark", "light", "mono", "ocean", "terminal", "dracula", "nord", "gruvbox", "solarized", "github"]
    muts k = 0
    while (k < custom_names.len()) {
        names = names.push(custom_names[k])
        k = k + 1
    }
    ret names
}

pub fn use_theme(p_name: string): bool {
    if (p_name == "dark") { ret apply_theme(p_name, 6, 0, 8, 8, 2, 3, 1, -1) }
    if (p_name == "light") { ret apply_theme(p_name, 4, 15, 244, 244, 28, 130, 124, -1) }
    if (p_name == "mono") { ret apply_theme(p_name, -1, -1, -1, -1, -1, -1, -1, -1) }
    if (p_name == "terminal") { ret apply_theme(p_name, 2, 0, 3, 2, 10, 3, 1, 2) }
    if (p_name == "ocean") {
        ret apply_theme(p_name, rgb(56, 189, 248), rgb(8, 47, 73), rgb(100, 116, 139), rgb(51, 65, 85),
                        rgb(52, 211, 153), rgb(251, 191, 36), rgb(248, 113, 113), -1)
    }
    if (p_name == "dracula") {
        ret apply_theme(p_name, rgb(189, 147, 249), rgb(40, 42, 54), rgb(98, 114, 164), rgb(68, 71, 90),
                        rgb(80, 250, 123), rgb(241, 250, 140), rgb(255, 85, 85), rgb(248, 248, 242))
    }
    if (p_name == "nord") {
        ret apply_theme(p_name, rgb(136, 192, 208), rgb(46, 52, 64), rgb(97, 110, 136), rgb(76, 86, 106),
                        rgb(163, 190, 140), rgb(235, 203, 139), rgb(191, 97, 106), rgb(216, 222, 233))
    }
    if (p_name == "gruvbox") {
        ret apply_theme(p_name, rgb(250, 189, 47), rgb(40, 40, 40), rgb(146, 131, 116), rgb(102, 92, 84),
                        rgb(184, 187, 38), rgb(254, 128, 25), rgb(251, 73, 52), rgb(235, 219, 178))
    }
    if (p_name == "solarized") {
        ret apply_theme(p_name, rgb(38, 139, 210), rgb(253, 246, 227), rgb(101, 123, 131), rgb(147, 161, 161),
                        rgb(133, 153, 0), rgb(181, 137, 0), rgb(220, 50, 47), rgb(131, 148, 150))
    }
    if (p_name == "github") {
        ret apply_theme(p_name, rgb(88, 166, 255), rgb(13, 17, 23), rgb(139, 148, 158), rgb(48, 54, 61),
                        rgb(63, 185, 80), rgb(210, 153, 34), rgb(248, 81, 73), rgb(201, 209, 217))
    }
    muts k = 0
    while (k < custom_names.len()) {
        if (custom_names[k] == p_name) {
            lt base = k * 8
            ret apply_theme(p_name, custom_colors[base], custom_colors[base + 1], custom_colors[base + 2],
                            custom_colors[base + 3], custom_colors[base + 4], custom_colors[base + 5],
                            custom_colors[base + 6], custom_colors[base + 7])
        }
        k = k + 1
    }
    ret false
}

pub fn current_theme(): string { ret theme_name }

pub fn theme_color(p_role: int): int {
    if (p_role < 0 || p_role > 7) { ret -1 }
    ret theme_colors[p_role]
}
