import .src.app as app
import .src.ui.engine as engine
import .src.core.style as palette
import .src.core.event as events
import .src.core.layout as layout
import .src.legacy.screen as screen
import .src.core.terminal as terminal
import .src.legacy.widget as widgets
import .src.ui.onglet as onglet
import .src.ui.markdown as markdown_engine
import .src.net.http as http
import .src.net.json as json
import .src.net.github as github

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
pub fn label(p_text: string): array { ret engine::label(p_text) }
pub fn paragraph(p_text: string): array { ret engine::paragraph(p_text) }
pub fn button(p_text: string): array { ret engine::button(p_text) }
pub fn input(p_hint: string): array { ret engine::input(p_hint) }
pub fn checkbox(p_text: string): array { ret engine::checkbox(p_text) }
pub fn progress(p_percent: int): array { ret engine::progress(p_percent) }
pub fn separator(): array { ret engine::separator() }
pub fn vseparator(): array { ret engine::vseparator() }
pub fn spacer(): array { ret engine::spacer() }
pub fn list(p_items: array): array { ret engine::list(p_items) }
pub fn tabs(p_titles: array, p_pages: array): array { ret engine::tabs(p_titles, p_pages) }
pub fn box(p_title: string, p_child: array): array { ret engine::box(p_title, p_child) }
pub fn pad(p_amount: int, p_child: array): array { ret engine::pad(p_amount, p_child) }
pub fn column(p_children: array): array { ret engine::column(p_children) }
pub fn row(p_children: array): array { ret engine::row(p_children) }

pub fn id(p_widget: array, p_id: string): array { ret engine::id(p_widget, p_id) }
pub fn with_style(p_widget: array, p_fg: int, p_bg: int, p_attributes: int): array {
    ret engine::with_style(p_widget, p_fg, p_bg, p_attributes)
}
pub fn fixed(p_widget: array, p_size: int): array { ret engine::fixed(p_widget, p_size) }
pub fn flex(p_widget: array, p_weight: int): array { ret engine::flex(p_widget, p_weight) }
pub fn align(p_widget: array, p_mode: int): array { ret engine::align(p_widget, p_mode) }
pub fn border(p_widget: array, p_mode: int): array { ret engine::border(p_widget, p_mode) }
pub fn checked_by_default(p_widget: array, p_checked: bool): array {
    ret engine::checked_by_default(p_widget, p_checked)
}
pub fn with_value(p_widget: array, p_value: string): array { ret engine::with_value(p_widget, p_value) }

pub fn markdown(p_text: string): array { ret engine::markdown(p_text) }
pub fn variant(p_widget: array, p_mode: int): array { ret engine::variant(p_widget, p_mode) }
pub fn gradient(p_widget: array, p_from: int, p_to: int): array { ret engine::gradient(p_widget, p_from, p_to) }

// Draws pending changes immediately (before a slow blocking call such as an HTTP request).
pub fn redraw_now(): bool { ret app::redraw_now() }

// ---- Reading and changing the running interface, by id ----
pub fn exists(p_id: string): bool { ret engine::exists(p_id) }
pub fn set_text(p_id: string, p_text: string) { engine::set_text(p_id, p_text) }
pub fn text_of(p_id: string): string { ret engine::text_of(p_id) }
pub fn set_progress(p_id: string, p_percent: int) { engine::set_progress(p_id, p_percent) }
pub fn progress_of(p_id: string): int { ret engine::progress_of(p_id) }
pub fn set_checked(p_id: string, p_checked: bool) { engine::set_checked(p_id, p_checked) }
pub fn checked(p_id: string): bool { ret engine::checked(p_id) }
pub fn set_items(p_id: string, p_items: array) { engine::set_items(p_id, p_items) }
pub fn set_item(p_id: string, p_index: int, p_text: string) { engine::set_item(p_id, p_index, p_text) }
pub fn item_count(p_id: string): int { ret engine::item_count(p_id) }
pub fn item_at(p_id: string, p_index: int): string { ret engine::item_at(p_id, p_index) }
pub fn selected(p_id: string): int { ret engine::selected(p_id) }
pub fn selected_text(p_id: string): string { ret engine::selected_text(p_id) }
pub fn set_selected(p_id: string, p_index: int) { engine::set_selected(p_id, p_index) }
pub fn set_style(p_id: string, p_fg: int, p_bg: int, p_attributes: int) {
    engine::set_style(p_id, p_fg, p_bg, p_attributes)
}
pub fn focus_id(p_id: string): bool { ret engine::focus_id(p_id) }
pub fn focused_id(): string { ret engine::focused_id() }
pub fn is_focused(p_id: string): bool { ret engine::is_focused(p_id) }
pub fn input_focused(): bool { ret engine::input_focused() }
pub fn focus_next(): bool { ret engine::focus_next() }
pub fn focus_previous(): bool { ret engine::focus_previous() }
pub fn request_redraw() { engine::request_redraw() }
pub fn text_width(p_text: string): int { ret engine::text_width(p_text) }
pub fn wrap(p_text: string, p_width: int): array { ret engine::wrap(p_text, p_width) }

// ---- Styles ----
pub fn rgb(p_red: int, p_green: int, p_blue: int): int { ret palette::rgb(p_red, p_green, p_blue) }
pub fn use_theme(p_name: string): bool { ret palette::use_theme(p_name) }
pub fn theme_names(): array { ret palette::theme_names() }
pub fn current_theme(): string { ret palette::current_theme() }
pub fn define_theme(p_name: string, p_accent: int, p_on_accent: int, p_muted: int, p_border: int,
                    p_success: int, p_warning: int, p_danger: int, p_text: int) {
    palette::define_theme(p_name, p_accent, p_on_accent, p_muted, p_border, p_success, p_warning, p_danger, p_text)
}
pub fn hex(p_text: string): int { ret palette::hex(p_text) }
pub fn color(p_name: string): int { ret palette::named(p_name) }
pub fn mix(p_first: int, p_second: int, p_percent: int): int { ret palette::mix(p_first, p_second, p_percent) }
pub fn lighten(p_color: int, p_percent: int): int { ret palette::lighten(p_color, p_percent) }
pub fn darken(p_color: int, p_percent: int): int { ret palette::darken(p_color, p_percent) }
pub fn contrast(p_background: int): int { ret palette::contrast(p_background) }
pub fn set_minimum_size(p_width: int, p_height: int) { engine::set_minimum_size(p_width, p_height) }
pub fn widget_class(p_kind: string): string { ret engine::class_of(p_kind) }
pub fn widget_kinds(p_class: string): array { ret engine::kinds_of(p_class) }
pub fn problems(): array { ret engine::problems() }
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
