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

// ---- Themes: semantic roles, so widgets follow the theme ----
pub fn role_accent(): int { ret 0 }
pub fn role_on_accent(): int { ret 1 }
pub fn role_muted(): int { ret 2 }
pub fn role_border(): int { ret 3 }
pub fn role_success(): int { ret 4 }
pub fn role_warning(): int { ret 5 }
pub fn role_danger(): int { ret 6 }
pub fn role_text(): int { ret 7 }

muts theme_colors = [6, 0, 8, 8, 2, 3, 1, -1]

pub fn use_theme(p_name: string): bool {
    if (p_name == "dark") {
        theme_colors = [6, 0, 8, 8, 2, 3, 1, -1]
        theme_name = p_name
        ret true
    }
    if (p_name == "light") {
        theme_colors = [4, 15, 244, 244, 28, 130, 124, -1]
        theme_name = p_name
        ret true
    }
    if (p_name == "mono") {
        theme_colors = [-1, -1, -1, -1, -1, -1, -1, -1]
        theme_name = p_name
        ret true
    }
    if (p_name == "ocean") {
        theme_colors = [rgb(56, 189, 248), rgb(8, 47, 73), rgb(100, 116, 139), rgb(51, 65, 85),
                        rgb(52, 211, 153), rgb(251, 191, 36), rgb(248, 113, 113), -1]
        theme_name = p_name
        ret true
    }
    if (p_name == "terminal") {
        theme_colors = [2, 0, 3, 2, 10, 3, 1, 2]
        theme_name = p_name
        ret true
    }
    ret false
}

pub fn current_theme(): string { ret theme_name }

pub fn theme_color(p_role: int): int {
    if (p_role < 0 || p_role > 7) { ret -1 }
    ret theme_colors[p_role]
}
