import curse

// ghcurse: a GitHub browser for the terminal, written in Goscript with curse::http / json.
//   Type "owner/repo" to open a repository, or words to search. Set GITHUB_TOKEN for
//   private repositories and higher rate limits.  Keys: Tab move, Enter open, q quit.

muts repo = [""]
muts res_names = []
muts res_info = []
muts iss_titles = []
muts iss_bodies = []
muts pr_titles = []
muts pr_bodies = []
muts cm_titles = []
muts cm_bodies = []
muts loaded = [0, 0, 0]

fn say(message: string) {
    curse::set_text("status", " " + message)
}

// Shows a message, paints it, then runs the (blocking) request.
fn busy(message: string) {
    curse::set_text("status", " ⏳ " + message)
    curse::redraw_now()
}

fn pad_lines(titles: array): array {
    if (titles.len() == 0) { ret ["(vide)"] }
    ret titles
}

fn load_repo(name: string) {
    repo[0] = name
    loaded = [0, 0, 0]
    busy("Chargement de " + name + "…")
    lt summary = curse::github::summary(name)
    if (summary == "") {
        say(curse::github::error())
        ret
    }
    lt readme = curse::github::readme(name)
    muts text = summary
    if (readme != "") { text = text + "\n---\n\n" + readme }
    curse::set_text("repo_md", text)
    curse::set_items("iss", ["…"])
    curse::set_items("prs", ["…"])
    curse::set_items("cms", ["…"])
    curse::set_text("iss_md", "Sélectionne un onglet pour charger.")
    curse::set_selected("views", 1)
    curse::set_item("views", 1, "Dépôt")
    say(name + " chargé.")
}

fn search_or_open() {
    lt q = curse::text_of("q")
    if (q == "") { say("Écris un dépôt (owner/repo) ou des mots à chercher.")
        ret }
    if (curse::wrap(q, 200).len() == 1 && gs_string_contains(q, "/") == 1 && gs_string_contains(q, " ") != 1) {
        load_repo(q)
        ret
    }
    busy("Recherche de « " + q + " »…")
    if (!curse::github::search_repos(q)) {
        say(curse::github::error())
        ret
    }
    res_names = curse::github::titles()
    res_info = curse::github::details()
    muts shown = []
    muts k = 0
    while (k < res_names.len()) {
        shown = shown.push(res_names[k] + "  " + res_info[k])
        k = k + 1
    }
    curse::set_items("res", pad_lines(shown))
    curse::set_selected("views", 0)
    curse::set_item("views", 0, "Résultats (" + res_names.len() + ")")
    curse::focus_id("res")
    say(res_names.len() + " dépôt(s). Entrée pour ouvrir.")
}

fn load_issues() {
    busy("Tickets de " + repo[0] + "…")
    if (!curse::github::issues(repo[0], "open")) { say(curse::github::error())
        ret }
    iss_titles = curse::github::titles()
    iss_bodies = curse::github::details()
    curse::set_items("iss", pad_lines(iss_titles))
    loaded[0] = 1
    curse::set_item("views", 2, "Tickets (" + iss_titles.len() + ")")
    show_issue()
    say(iss_titles.len() + " ticket(s) ouvert(s).")
}

fn load_prs() {
    busy("Pull requests de " + repo[0] + "…")
    if (!curse::github::pulls(repo[0], "open")) { say(curse::github::error())
        ret }
    pr_titles = curse::github::titles()
    pr_bodies = curse::github::details()
    curse::set_items("prs", pad_lines(pr_titles))
    loaded[1] = 1
    curse::set_item("views", 3, "Pull requests (" + pr_titles.len() + ")")
    show_pr()
    say(pr_titles.len() + " pull request(s) ouverte(s).")
}

fn load_commits() {
    busy("Commits de " + repo[0] + "…")
    if (!curse::github::commits(repo[0])) { say(curse::github::error())
        ret }
    cm_titles = curse::github::titles()
    cm_bodies = curse::github::details()
    curse::set_items("cms", pad_lines(cm_titles))
    loaded[2] = 1
    show_commit()
    say(cm_titles.len() + " commit(s).")
}

fn show_issue() {
    lt at = curse::selected("iss")
    if (at >= 0 && at < iss_bodies.len()) { curse::set_text("iss_md", iss_bodies[at]) }
    else { curse::set_text("iss_md", "Aucun ticket ouvert.") }
}
fn show_pr() {
    lt at = curse::selected("prs")
    if (at >= 0 && at < pr_bodies.len()) { curse::set_text("prs_md", pr_bodies[at]) }
    else { curse::set_text("prs_md", "Aucune pull request ouverte.") }
}
fn show_commit() {
    lt at = curse::selected("cms")
    if (at >= 0 && at < cm_bodies.len()) { curse::set_text("cms_md", cm_bodies[at]) }
}

fn on_view(index: int) {
    if (repo[0] == "") { ret }
    if (index == 2 && loaded[0] == 0) { load_issues() }
    if (index == 3 && loaded[1] == 0) { load_prs() }
    if (index == 4 && loaded[2] == 0) { load_commits() }
}

fn split_view(list_id: string, md_id: string, placeholder: string): array {
    ret curse::row([
        curse::flex(curse::box("Liste", curse::id(curse::list(["…"]), list_id)), 2),
        curse::flex(curse::box("Détail", curse::id(curse::markdown(placeholder), md_id)), 3)
    ])
}

lt root = curse::column([
    curse::id(curse::label("  ghcurse · GitHub dans le terminal"), "title"),
    curse::fixed(curse::row([
        curse::flex(curse::id(curse::input("owner/repo ou mots-clés"), "q"), 1),
        curse::fixed(curse::id(curse::button("Aller"), "go"), 9)
    ]), 1),
    curse::flex(curse::id(curse::onglet::lateral(
        ["Résultats", "Dépôt", "Tickets", "Pull requests", "Commits"], [
        curse::row([
            curse::flex(curse::box("Dépôts", curse::id(curse::list(["Cherche un dépôt ci-dessus."]), "res")), 1)
        ]),
        curse::box("README", curse::id(curse::markdown("# ghcurse\n\nOuvre un dépôt avec `owner/repo` ou lance une recherche."), "repo_md")),
        split_view("iss", "iss_md", "Sélectionne un onglet pour charger."),
        split_view("prs", "prs_md", ""),
        split_view("cms", "cms_md", "")
    ]), "views"), 1),
    curse::id(curse::label(" Prêt. Entrée dans le champ pour chercher · Tab navigue · q quitte"), "status")
])

fn on_event(event, root): bool {
    if (event[0] == "start") {
        curse::use_theme("github")
        curse::focus_id("q")
        ret true
    }
    if (event[0] == "key" && event[1] == 113 && !curse::input_focused()) { ret false }
    if (event[0] == "action") {
        lt who = event[4]
        if (who == "go" || who == "q") { search_or_open() }
        if (who == "res") {
            lt at = event[1]
            if (at >= 0 && at < res_names.len()) { load_repo(res_names[at]) }
        }
    }
    if (event[0] == "change") {
        lt who2 = event[4]
        if (who2 == "views") { on_view(event[1]) }
        if (who2 == "iss") { show_issue() }
        if (who2 == "prs") { show_pr() }
        if (who2 == "cms") { show_commit() }
    }
    ret true
}

curse::run(root, on_event)
