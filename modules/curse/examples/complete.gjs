import curse

// Widgets are found by id, never through the variables used to build the tree:
// Goscript copies arrays by value, so the tree owns its own copy.
muts count = [0]
muts ticks = [0]
lt spinner = ["◴", "◷", "◶", "◵"]

lt root = curse::pad(1, curse::box("CURSE · terminal studio", curse::column([
    curse::label("Interface interactive 100 % Goscript  ·  clavier et souris  ·  UTF-8"),
    curse::separator(),
    curse::id(curse::label("Compteur : 0"), "counter"),
    curse::row([
        curse::id(curse::button("−  Diminuer"), "dec"),
        curse::id(curse::button("+  Augmenter"), "inc"),
        curse::id(curse::button("↺  Réinitialiser"), "reset")
    ]),
    curse::id(curse::progress(0), "gauge"),
    curse::spacer(),
    curse::row([
        curse::id(curse::input("Écris ton nom…"), "name"),
        curse::id(curse::button("Dire bonjour"), "greet")
    ]),
    curse::id(curse::checkbox("Afficher le message en vert"), "green"),
    curse::id(curse::label("Prêt. Tab / Maj+Tab pour naviguer, clic possible."), "status"),
    curse::flex(curse::spacer(), 1),
    curse::id(curse::label("Entrée : activer  ·  Tab : naviguer  ·  q : quitter"), "footer"),
    curse::id(curse::label("● En direct"), "pulse")
])))

fn refresh() {
    curse::set_text("counter", "Compteur : " + count[0])
    muts level = count[0] * 10
    if (level < 0) { level = 0 }
    if (level > 100) { level = 100 }
    curse::set_progress("gauge", level)
}

fn on_event(event, root): bool {
    if (event[0] == "timeout") {
        ticks[0] = (ticks[0] + 1) % 4
        curse::set_text("pulse", spinner[ticks[0]] + " En direct")
        ret true
    }
    if (event[0] == "key" && event[1] == 113 && !curse::input_focused()) { ret false }
    if (event[0] == "change" && event[4] == "green") {
        if (curse::checked("green")) { curse::set_style("status", 2, -2, -1) }
        else { curse::set_style("status", -2, -2, -1) }
    }
    if (event[0] == "action") {
        lt who = event[4]
        if (who == "inc") { count[0] = count[0] + 1
            curse::set_text("status", "Compteur augmenté.") }
        if (who == "dec") { count[0] = count[0] - 1
            curse::set_text("status", "Compteur diminué.") }
        if (who == "reset") { count[0] = 0
            curse::set_text("status", "Compteur remis à zéro.") }
        if (who == "greet" || who == "name") {
            lt entered = curse::text_of("name")
            if (entered == "") { curse::set_text("status", "Saisis ton nom dans le champ.") }
            else { curse::set_text("status", "Bonjour, " + entered + " !") }
        }
        refresh()
    }
    ret true
}

curse::run(root, on_event)
