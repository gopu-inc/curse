import .src.app as app
import .src.ui as ui
import .src.style as palette
import .src.event as events
import .src.layout as layout
import .src.screen as screen
import .src.terminal as terminal
import .src.widget as widgets

// Short aliases for common functions; grouped modules expose the full API.
// Parameters start with p_: Goscript leaks parameter names into the module scope.
pub fn run(p_root: array, p_on_event): bool { ret app::run(p_root, p_on_event) }
pub fn run_at(p_root: array, p_on_event, p_fps: int): bool { ret app::run_at(p_root, p_on_event, p_fps) }
pub fn run_legacy(p_root: array, p_on_event): bool { ret app::run_legacy(p_root, p_on_event) }

pub fn rect(left: int, top: int, width: int, height: int): array {
    ret layout::rect(left, top, width, height)
}
pub fn split_horizontal(area: array, first_width: int): array {
    ret layout::split_horizontal(area, first_width)
}
pub fn split_vertical(area: array, first_height: int): array {
    ret layout::split_vertical(area, first_height)
}
pub fn center(area: array, width: int, height: int): array {
    ret layout::center(area, width, height)
}
pub fn inset(area: array, top: int, right: int, bottom: int, left: int): array {
    ret layout::inset(area, top, right, bottom, left)
}

// ---- Widgets (ui.gjs) ----
pub fn label(p_text: string): array { ret ui::label(p_text) }
pub fn paragraph(p_text: string): array { ret ui::paragraph(p_text) }
pub fn button(p_text: string): array { ret ui::button(p_text) }
pub fn input(p_hint: string): array { ret ui::input(p_hint) }
pub fn checkbox(p_text: string): array { ret ui::checkbox(p_text) }
pub fn progress(p_percent: int): array { ret ui::progress(p_percent) }
pub fn separator(): array { ret ui::separator() }
pub fn vseparator(): array { ret ui::vseparator() }
pub fn spacer(): array { ret ui::spacer() }
pub fn list(p_items: array): array { ret ui::list(p_items) }
pub fn tabs(p_titles: array, p_pages: array): array { ret ui::tabs(p_titles, p_pages) }
pub fn box(p_title: string, p_child: array): array { ret ui::box(p_title, p_child) }
pub fn pad(p_amount: int, p_child: array): array { ret ui::pad(p_amount, p_child) }
pub fn column(p_children: array): array { ret ui::column(p_children) }
pub fn row(p_children: array): array { ret ui::row(p_children) }

pub fn id(p_widget: array, p_id: string): array { ret ui::id(p_widget, p_id) }
pub fn with_style(p_widget: array, p_fg: int, p_bg: int, p_attributes: int): array {
    ret ui::with_style(p_widget, p_fg, p_bg, p_attributes)
}
pub fn fixed(p_widget: array, p_size: int): array { ret ui::fixed(p_widget, p_size) }
pub fn flex(p_widget: array, p_weight: int): array { ret ui::flex(p_widget, p_weight) }
pub fn align(p_widget: array, p_mode: int): array { ret ui::align(p_widget, p_mode) }
pub fn border(p_widget: array, p_mode: int): array { ret ui::border(p_widget, p_mode) }
pub fn checked_by_default(p_widget: array, p_checked: bool): array {
    ret ui::checked_by_default(p_widget, p_checked)
}
pub fn with_value(p_widget: array, p_value: string): array { ret ui::with_value(p_widget, p_value) }

// ---- Reading and changing the running interface, by id ----
pub fn exists(p_id: string): bool { ret ui::exists(p_id) }
pub fn set_text(p_id: string, p_text: string) { ui::set_text(p_id, p_text) }
pub fn text_of(p_id: string): string { ret ui::text_of(p_id) }
pub fn set_progress(p_id: string, p_percent: int) { ui::set_progress(p_id, p_percent) }
pub fn progress_of(p_id: string): int { ret ui::progress_of(p_id) }
pub fn set_checked(p_id: string, p_checked: bool) { ui::set_checked(p_id, p_checked) }
pub fn checked(p_id: string): bool { ret ui::checked(p_id) }
pub fn set_items(p_id: string, p_items: array) { ui::set_items(p_id, p_items) }
pub fn item_count(p_id: string): int { ret ui::item_count(p_id) }
pub fn item_at(p_id: string, p_index: int): string { ret ui::item_at(p_id, p_index) }
pub fn selected(p_id: string): int { ret ui::selected(p_id) }
pub fn selected_text(p_id: string): string { ret ui::selected_text(p_id) }
pub fn set_selected(p_id: string, p_index: int) { ui::set_selected(p_id, p_index) }
pub fn set_style(p_id: string, p_fg: int, p_bg: int, p_attributes: int) {
    ui::set_style(p_id, p_fg, p_bg, p_attributes)
}
pub fn focus_id(p_id: string): bool { ret ui::focus_id(p_id) }
pub fn focused_id(): string { ret ui::focused_id() }
pub fn is_focused(p_id: string): bool { ret ui::is_focused(p_id) }
pub fn input_focused(): bool { ret ui::input_focused() }
pub fn focus_next(): bool { ret ui::focus_next() }
pub fn focus_previous(): bool { ret ui::focus_previous() }
pub fn request_redraw() { ui::request_redraw() }
pub fn text_width(p_text: string): int { ret ui::text_width(p_text) }
pub fn wrap(p_text: string, p_width: int): array { ret ui::wrap(p_text, p_width) }

// ---- Styles ----
pub fn rgb(p_red: int, p_green: int, p_blue: int): int { ret palette::rgb(p_red, p_green, p_blue) }
pub fn use_theme(p_name: string): bool { ret palette::use_theme(p_name) }
pub fn bold(): int { ret palette::bold() }
pub fn dim(): int { ret palette::dim() }
pub fn italic(): int { ret palette::italic() }
pub fn underline(): int { ret palette::underline() }
pub fn reverse(): int { ret palette::reverse() }

pub fn poll(p_timeout_ms: int): array { ret events::poll(p_timeout_ms) }
pub fn decode_byte(p_key_code: int, p_timeout_ms: int): array {
    ret events::decode_byte(p_key_code, p_timeout_ms)
}

pub fn terminal_width(): int { ret terminal::width() }
pub fn terminal_height(): int { ret terminal::height() }
pub fn terminal_size(): array { ret terminal::size() }
pub fn terminal_start(): bool { ret terminal::start() }
pub fn terminal_stop() { terminal::stop() }
pub fn terminal_clear() { terminal::clear() }
pub fn terminal_show_cursor() { terminal::show_cursor() }
pub fn terminal_hide_cursor() { terminal::hide_cursor() }
pub fn terminal_reset_style() { terminal::reset_style() }
pub fn terminal_enable_mouse(): bool { ret terminal::enable_mouse() }
pub fn terminal_disable_mouse(): bool { ret terminal::disable_mouse() }
pub fn terminal_set_title(p_text: string): bool { ret terminal::set_title(p_text) }
pub fn terminal_move_to(x: int, y: int) { terminal::move_to(x, y) }
pub fn terminal_write(text: string) { terminal::write(text) }
pub fn terminal_flush(): bool { ret terminal::flush() }
pub fn terminal_write_frame(frame: string): bool { ret terminal::write_frame(frame) }
pub fn terminal_take_resize(): bool { ret terminal::take_resize() }
pub fn terminal_truecolor(): bool { ret terminal::truecolor() }
pub fn terminal_color256(): bool { ret terminal::color256() }
pub fn terminal_unicode(): bool { ret terminal::unicode() }
pub fn terminal_utf8_length(text: string, byte_offset: int): int {
    ret terminal::utf8_length(text, byte_offset)
}
pub fn terminal_cell_width(text: string, byte_offset: int): int {
    ret terminal::cell_width(text, byte_offset)
}
pub fn terminal_read_byte(timeout_ms: int): int { ret terminal::read_byte(timeout_ms) }
pub fn terminal_read_utf8_char(first_byte: int, timeout_ms: int): string {
    ret terminal::read_utf8_char(first_byte, timeout_ms)
}
pub fn terminal_now_ms(): int { ret terminal::now_ms() }

pub fn screen_create(width: int, height: int): array { ret screen::create(width, height) }
pub fn screen_width(buffer: array): int { ret screen::width(buffer) }
pub fn screen_height(buffer: array): int { ret screen::height(buffer) }
pub fn screen_begin_frame(buffer: array) { screen::begin_frame(buffer) }
pub fn screen_invalidate(buffer: array) { screen::invalidate(buffer) }
pub fn screen_cell(buffer: array, x: int, y: int): array { ret screen::cell(buffer, x, y) }
pub fn screen_put(buffer: array, x: int, y: int, glyph: string, foreground: int,
                  background: int, attributes: int, cell_width: int) {
    screen::put(buffer, x, y, glyph, foreground, background, attributes, cell_width)
}
pub fn screen_put_text(buffer: array, x: int, y: int, text: string, max_width: int,
                       foreground: int, background: int, attributes: int) {
    screen::put_text(buffer, x, y, text, max_width, foreground, background, attributes)
}
pub fn screen_build_frame(buffer: array): string { ret screen::build_frame(buffer) }
pub fn screen_present(buffer: array): bool { ret screen::present(buffer) }

// Draws a widget built with curse::widgets::* into a screen buffer (cell-buffer API).
pub fn render(p_widget: array, p_buffer: array, p_x: int, p_y: int, p_w: int, p_h: int) {
    widgets::render(p_widget, p_buffer, p_x, p_y, p_w, p_h)
}
