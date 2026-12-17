import .core.terminal as terminal
import .core.event as events
import .legacy.widget as widgets
import .ui.engine as engine

// Draws pending changes right now. Use it before a slow blocking call (an HTTP request)
// so "Loading…" is visible while the program waits.
pub fn redraw_now(): bool { ret present() }

fn present(): bool {
    lt frame = engine::render(terminal::width(), terminal::height())
    if (frame == "") { ret true }
    ret terminal::write_frame(frame)
}

// Runs the interface described by p_root (see ui.gjs) at up to 60 frames per second.
// on_event(event, root) receives every input event plus the engine's "action" and
// "change" events, preceded by one "start" event; return false to quit.
pub fn run(p_root: array, p_on_event) {
    ret run_at(p_root, p_on_event, 60)
}

pub fn run_at(p_root: array, p_on_event, p_fps: int) {
    muts target_fps = p_fps
    if (target_fps < 1) { target_fps = 1 }
    if (target_fps > 240) { target_fps = 240 }
    muts frame_interval = 1000 / target_fps
    if (frame_interval < 4) { frame_interval = 4 }
    engine::load(p_root)
    lt found = engine::problems()
    if (found.len() > 0) {
        muts report = "curse: invalid interface:"
        muts k = 0
        while (k < found.len()) {
            report = report + " " + found[k] + ";"
            k = k + 1
        }
        throw report
    }
    if (!terminal::start()) {
        print("curse: interactive input requires a terminal")
        ret false
    }
    try {
        terminal::enable_mouse()
        terminal::cursor_visible(false)
        engine::invalidate()
        // "start" is sent once, right after the interface is loaded: set the initial
        // focus, fill lists and so on from there.
        muts running = p_on_event(["start", 0, terminal::width(), terminal::height(), ""], p_root)
        if (!present()) { throw "curse: failed to write initial frame" }
        muts last_frame = terminal::now_ms()
        while (running) {
            lt now = terminal::now_ms()
            muts elapsed = now - last_frame
            if (elapsed < 0) { elapsed = elapsed + 2000000000 }
            muts wait_ms = frame_interval - elapsed
            if (wait_ms < 0) { wait_ms = 0 }
            lt incoming = events::poll(wait_ms)
            if (incoming[0] == "quit") {
                running = false
            } else if (incoming[0] == "closed") {
                running = false
            } else {
                if (incoming[0] == "key") { engine::handle_key(incoming[1], incoming[4]) }
                if (incoming[0] == "mouse") { engine::handle_mouse(incoming[1], incoming[2], incoming[3], incoming[4]) }
                if (incoming[0] == "resize") { engine::invalidate() }
                running = p_on_event(incoming, p_root)
                while (running && engine::has_event()) {
                    running = p_on_event(engine::next_event(), p_root)
                }
                lt after_event = terminal::now_ms()
                muts frame_elapsed = after_event - last_frame
                if (frame_elapsed < 0) { frame_elapsed = frame_elapsed + 2000000000 }
                if (running && frame_elapsed >= frame_interval) {
                    if (!present()) { throw "curse: failed to write frame" }
                    last_frame = terminal::now_ms()
                }
            }
        }
    } catch (error) {
        throw error
    } finally {
        terminal::disable_mouse()
        terminal::cursor_visible(true)
        terminal::stop()
    }
    ret true
}

// ---- Legacy loop: the original widget-array renderer, kept for existing programs ----

fn draw_legacy(p_root: array): bool {
    lt frame = widgets::render_terminal(p_root, terminal::width(), terminal::height())
    ret terminal::write_frame(frame)
}

pub fn run_legacy(p_root: array, p_on_event) {
    ret run_legacy_at(p_root, p_on_event, 120)
}

pub fn run_legacy_at(p_root: array, p_on_event, p_fps: int) {
    muts target_fps = p_fps
    if (target_fps < 1) { target_fps = 1 }
    if (target_fps > 240) { target_fps = 240 }
    lt frame_interval = 1000 / target_fps
    if (frame_interval < 4) { frame_interval = 4 }
    if (!terminal::start()) {
        print("curse: interactive input requires a terminal")
        ret false
    }
    try {
        widgets::invalidate_terminal(p_root)
        widgets::focus_first(p_root)
        if (!draw_legacy(p_root)) { throw "curse: failed to write initial frame" }
        muts running = true
        muts last_frame = terminal::now_ms()
        while (running) {
            lt now = terminal::now_ms()
            muts elapsed = now - last_frame
            if (elapsed < 0) { elapsed = elapsed + 2000000000 }
            muts wait_ms = frame_interval - elapsed
            if (wait_ms < 0) { wait_ms = 0 }
            lt incoming = events::poll(wait_ms)
            if (incoming[0] == "quit") {
                running = false
            } else if (incoming[0] == "closed") {
                running = false
            } else {
                if (incoming[0] == "key") {
                    if (incoming[4] != "") { widgets::handle_text(p_root, incoming[4]) }
                    else { widgets::handle_key(p_root, incoming[1]) }
                }
                running = p_on_event(incoming, p_root)
                lt after_event = terminal::now_ms()
                muts frame_elapsed = after_event - last_frame
                if (frame_elapsed < 0) { frame_elapsed = frame_elapsed + 2000000000 }
                if (running && frame_elapsed >= frame_interval) {
                    if (incoming[0] == "resize") {
                        terminal::clear()
                        widgets::invalidate_terminal(p_root)
                    }
                    if (!draw_legacy(p_root)) { throw "curse: failed to write frame" }
                    last_frame = terminal::now_ms()
                }
            }
        }
    } catch (error) {
        throw error
    } finally {
        terminal::stop()
    }
    ret true
}
