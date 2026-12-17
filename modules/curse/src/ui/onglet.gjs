// curse::onglet — ready-made tab layouts built on the tabs widget.
//
// Five looks, all keyboard (←→ or ↑↓, Home, End), mouse and Tab-focus aware:
//   haut      classic underlined titles       onglet::haut(titles, pages)
//   boite     [boxed] active title            onglet::boite(titles, pages)
//   pilules   pills with an accent background onglet::pilules(titles, pages)
//   lateral   titles in a left sidebar        onglet::lateral(titles, pages)
//   etapes    numbered steps (1 › 2 › 3)      onglet::etapes(titles, pages)
// and a wizard: onglet::assistant(id, titles, pages) adds Previous / Next buttons.
// Give the result an id with curse::id(...) to read or change it later.

import .engine as engine

// Set by suivre() when Next is pressed on the last step; read once by termine().
muts finished_id = ""

fn num(p_value: int): string { ret "" + p_value }

pub fn haut(p_titles: array, p_pages: array): array { ret engine::tabs(p_titles, p_pages) }
pub fn boite(p_titles: array, p_pages: array): array { ret engine::variant(engine::tabs(p_titles, p_pages), 1) }
pub fn pilules(p_titles: array, p_pages: array): array { ret engine::variant(engine::tabs(p_titles, p_pages), 2) }
pub fn lateral(p_titles: array, p_pages: array): array { ret engine::variant(engine::tabs(p_titles, p_pages), 3) }
pub fn etapes(p_titles: array, p_pages: array): array { ret engine::variant(engine::tabs(p_titles, p_pages), 4) }

// Steps with a button bar underneath. Buttons are named <id>_prev and <id>_next; pass every
// event to suivre() from your on_event so they move between steps.
pub fn assistant(p_id: string, p_titles: array, p_pages: array): array {
    ret engine::column([
        engine::flex(engine::id(etapes(p_titles, p_pages), p_id), 1),
        engine::fixed(engine::row([
            engine::id(engine::button("◀ Précédent"), p_id + "_prev"),
            engine::id(engine::button("Suivant ▶"), p_id + "_next")
        ]), 1)
    ])
}

// Index of the active tab.
pub fn actif(p_id: string): int { ret engine::selected(p_id) }

// Selects a tab (wraps around).
pub fn choisir(p_id: string, p_index: int) { engine::set_selected(p_id, p_index) }

// Changes one tab title.
pub fn titre(p_id: string, p_index: int, p_text: string) { engine::set_item(p_id, p_index, p_text) }

// "Issues (12)": shows the count next to a base title; no badge when the count is 0.
pub fn badge(p_id: string, p_index: int, p_base: string, p_count: int) {
    if (p_count > 0) { engine::set_item(p_id, p_index, p_base + " (" + num(p_count) + ")") }
    else { engine::set_item(p_id, p_index, p_base) }
}

// Handles the wizard buttons. Returns true when the event was one of them.
// On the last step the button reads "Terminer"; pressing it makes termine() return true.
pub fn suivre(p_event: array, p_id: string): bool {
    if (p_event[0] != "action") { ret false }
    lt which = p_event[4]
    lt total = engine::item_count(p_id)
    lt current = engine::selected(p_id)
    if (which == p_id + "_prev") {
        if (current > 0) { engine::set_selected(p_id, current - 1) }
        ret true
    }
    if (which == p_id + "_next") {
        if (current < total - 1) { engine::set_selected(p_id, current + 1) }
        else { finished_id = p_id }
        ret true
    }
    ret false
}

// Keeps the wizard buttons in line with the step: no Previous on the first, "Terminer" on
// the last. Call it after suivre() and after every "change" event of the wizard.
pub fn rafraichir(p_id: string) {
    lt total = engine::item_count(p_id)
    lt current = engine::selected(p_id)
    if (current <= 0) { engine::set_text(p_id + "_prev", "—") }
    else { engine::set_text(p_id + "_prev", "◀ Précédent") }
    if (current >= total - 1) { engine::set_text(p_id + "_next", "Terminer ✓") }
    else { engine::set_text(p_id + "_next", "Suivant ▶") }
}

// True once, right after "Terminer" was pressed on the last step (call it after suivre()).
pub fn termine(p_event: array, p_id: string): bool {
    if (finished_id != p_id) { ret false }
    finished_id = ""
    ret true
}
