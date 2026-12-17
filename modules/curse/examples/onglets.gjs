import curse

// Tour of curse::onglet, Markdown and colours. Keys: t = next theme, q = quit.

lt doc = "# Markdown dans Curse\n\nLe widget `markdown` affiche du **Markdown** avec *italique*, ~~rature~~, `code` et des [liens](https://github.com/gopu-inc/curse).\n\n## Listes\n\n- éléments imbriqués\n  - niveau 2\n- [x] tâche faite\n- [ ] tâche à faire\n\n> Défilement : ↑↓, PgUp/PgDn, molette.\n\n```gjs\nlt root = curse::markdown(texte)\n```\n\n| Variante | Appel |\n|---|---|\n| classique | onglet::haut |\n| latérale | onglet::lateral |\n\n---\n\nFin."

lt wizard_pages = [
    curse::column([curse::label("Étape 1 : choisis un nom"), curse::id(curse::input("Nom du projet"), "proj")]),
    curse::column([curse::label("Étape 2 : options"), curse::checkbox("Activer la souris"), curse::checkbox("Thème sombre")]),
    curse::column([curse::label("Étape 3 : terminé !"), curse::id(curse::label(""), "recap")])
]

lt root = curse::column([
    curse::id(curse::label(" CURSE · onglets, Markdown et couleurs"), "title"),
    curse::flex(curse::id(curse::onglet::pilules(["Variantes", "Markdown", "Couleurs", "Assistant"], [
        curse::column([
            curse::label("classique"),
            curse::fixed(curse::onglet::haut(["Un", "Deux", "Trois"], [curse::label("page un"), curse::label("page deux"), curse::label("page trois")]), 3),
            curse::label("boîte"),
            curse::fixed(curse::onglet::boite(["Un", "Deux", "Trois"], [curse::label("page un"), curse::label("page deux"), curse::label("page trois")]), 3),
            curse::label("étapes"),
            curse::fixed(curse::onglet::etapes(["Compte", "Options", "Fin"], [curse::label("page compte"), curse::label("page options"), curse::label("page fin")]), 3),
            curse::label("latéral"),
            curse::flex(curse::onglet::lateral(["Fichiers", "Git", "Outils"], [curse::label("explorateur de fichiers"), curse::label("historique git"), curse::label("outils")]), 1)
        ]),
        curse::box("README.md", curse::id(curse::markdown(doc), "doc")),
        curse::column([
            curse::label("Dégradé 24 bits :"),
            curse::id(curse::gradient(curse::progress(80), curse::hex("#22c55e"), curse::hex("#ef4444")), "g1"),
            curse::id(curse::gradient(curse::progress(55), curse::color("teal"), curse::color("pink")), "g2"),
            curse::spacer(),
            curse::id(curse::label("Thème : dark"), "theme_name"),
            curse::label("Appuie sur t pour parcourir 10 thèmes.")
        ]),
        curse::onglet::assistant("wiz", ["Nom", "Options", "Fin"], wizard_pages)
    ]), "main"), 1),
    curse::id(curse::label(" ←→ changer d'onglet · Tab focus · t thème · q quitter"), "help")
])

muts theme_pos = [0]

fn on_event(event, root): bool {
    if (event[0] == "start") {
        curse::focus_id("main")
        curse::onglet::rafraichir("wiz")
        ret true
    }
    if (event[0] == "key" && !curse::input_focused()) {
        if (event[1] == 113) { ret false }
        if (event[1] == 116) {
            lt names = curse::theme_names()
            theme_pos[0] = (theme_pos[0] + 1) % names.len()
            curse::use_theme(names[theme_pos[0]])
            curse::set_text("theme_name", "Thème : " + names[theme_pos[0]])
            curse::request_redraw()
        }
    }
    if (curse::onglet::suivre(event, "wiz")) { curse::onglet::rafraichir("wiz") }
    if (curse::onglet::termine(event, "wiz")) {
        curse::set_text("recap", "Projet « " + curse::text_of("proj") + " » créé.")
    }
    if (event[0] == "change" && event[4] == "wiz") { curse::onglet::rafraichir("wiz") }
    ret true
}

curse::run(root, on_event)
