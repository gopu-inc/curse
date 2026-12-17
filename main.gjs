import curse

// Curse Studio: a small task manager written entirely in Goscript.
// Tabs, a scrollable list, text input, checkbox, progress bar, themes, mouse support.

muts titles = []
muts done = []
muts log_lines = []
muts theme_index = [0]

fn display_items(): array {
    muts shown = []
    muts k = 0
    while (k < titles.len()) {
        if (done[k] == 1) { shown = shown.push("[x] " + titles[k]) }
        else { shown = shown.push("[ ] " + titles[k]) }
        k = k + 1
    }
    ret shown
}

fn count_done(): int {
    muts total = 0
    muts k = 0
    while (k < titles.len()) {
        total = total + done[k]
        k = k + 1
    }
    ret total
}

fn note(message: string) {
    log_lines = log_lines.push(message)
    muts text_all = ""
    muts first = log_lines.len() - 5
    if (first < 0) { first = 0 }
    muts k = first
    while (k < log_lines.len()) {
        if (text_all != "") { text_all = text_all + "\n" }
        text_all = text_all + "• " + log_lines[k]
        k = k + 1
    }
    curse::set_text("log", text_all)
    curse::set_text("status", " " + message)
}

fn refresh() {
    curse::set_items("tasks", display_items())
    lt total = titles.len()
    lt finished = count_done()
    muts percent = 0
    if (total > 0) { percent = finished * 100 / total }
    curse::set_progress("progress", percent)
    curse::set_text("stat_total", "  Tâches : " + total)
    curse::set_text("stat_done", "  Terminées : " + finished + " (" + percent + " %)")
}

fn add_task() {
    lt entered = curse::text_of("new_task")
    if (entered == "") {
        curse::set_text("status", " Écris d'abord une tâche.")
        ret
    }
    titles = titles.push(entered)
    done = done.push(0)
    curse::set_text("new_task", "")
    note("Ajoutée : " + entered)
    refresh()
}

fn remove_where(only_done: bool) {
    muts kept_titles = []
    muts kept_done = []
    muts removed = 0
    muts k = 0
    lt chosen = curse::selected("tasks")
    while (k < titles.len()) {
        muts drop = false
        if (only_done) { drop = done[k] == 1 }
        else { drop = k == chosen }
        if (drop) { removed = removed + 1 }
        else {
            kept_titles = kept_titles.push(titles[k])
            kept_done = kept_done.push(done[k])
        }
        k = k + 1
    }
    titles = kept_titles
    done = kept_done
    note("Supprimées : " + removed)
    refresh()
}

fn toggle_selected() {
    lt chosen = curse::selected("tasks")
    if (chosen < 0 || chosen >= titles.len()) { ret }
    done[chosen] = 1 - done[chosen]
    note("Basculée : " + titles[chosen])
    refresh()
}

fn next_theme() {
    lt available = curse::theme_names()
    theme_index[0] = (theme_index[0] + 1) % available.len()
    curse::use_theme(available[theme_index[0]])
    curse::request_redraw()
    curse::set_text("theme_label", " Thème actuel : " + curse::current_theme())
}

fn on_event(event, root): bool {
    if (event[0] == "start") {
        curse::focus_id("new_task")
        refresh()
        curse::set_text("theme_label", " Thème actuel : " + curse::current_theme())
        ret true
    }
    if (event[0] == "key" && !curse::input_focused()) {
        if (event[1] == 113) { ret false }
        if (event[1] == 116) { next_theme() }
    }
    if (event[0] == "action") {
        lt who = event[4]
        if (who == "add" || who == "new_task") { add_task() }
        if (who == "toggle" || who == "tasks") { toggle_selected() }
        if (who == "delete") { remove_where(false) }
        if (who == "clear") { remove_where(true) }
    }
    ret true
}

titles = ["Découvrir Curse", "Essayer la souris", "Changer de thème (t)"]
done = [0, 0, 0]
lt page_tasks = curse::column([
    curse::row([
        curse::flex(curse::id(curse::input("Nouvelle tâche… (Entrée pour ajouter)"), "new_task"), 1),
        curse::fixed(curse::id(curse::button("Ajouter"), "add"), 11)
    ]),
    curse::flex(curse::box("Tâches · ↑↓ choisir, Entrée basculer", curse::id(curse::list([]), "tasks")), 1),
    curse::row([
        curse::id(curse::button("Basculer"), "toggle"),
        curse::id(curse::button("Supprimer"), "delete"),
        curse::id(curse::button("Vider terminées"), "clear")
    ]),
    curse::id(curse::progress(0), "progress")
])

lt page_stats = curse::column([
    curse::id(curse::label("—"), "stat_total"),
    curse::id(curse::label("—"), "stat_done"),
    curse::separator(),
    curse::flex(curse::box("Journal", curse::id(curse::paragraph("Aucune action pour l'instant."), "log")), 1)
])

lt about_text = "# Curse\n\nFramework d'**interface terminal** écrit à 100 % en *Goscript*.\n\n## Ce qui est inclus\n\n- widgets : `label`, `input`, `list`, `tabs`, `markdown`…\n- événements clavier et **souris**\n- couleurs 24 bits et **10 thèmes**\n- réseau : `curse::http`, `curse::json`, `curse::github`\n\n## Raccourcis\n\n| Touche | Action |\n|---|---|\n| t | changer de thème |\n| Tab | naviguer |\n| q | quitter |\n\nEssaie aussi `examples/ghcurse.gjs` : GitHub dans le terminal."

lt page_about = curse::column([
    curse::flex(curse::id(curse::markdown(about_text), "about"), 1),
    curse::id(curse::label(""), "theme_label")
])

lt root = curse::column([
    curse::id(curse::label("  CURSE STUDIO"), "title"),
    curse::flex(curse::id(curse::tabs(["Tâches", "Statistiques", "À propos"], [page_tasks, page_stats, page_about]), "tabs"), 1),
    curse::id(curse::label(" Prêt."), "status")
])

curse::run(root, on_event)
