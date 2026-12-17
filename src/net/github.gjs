// A small GitHub client for Curse apps (api.github.com, read-only by default).
//
// Fill the flat result tables with one call, read them with the getters, repeat. Anonymous
// calls are limited by GitHub (60 per hour); set a token with set_token() or the
// GITHUB_TOKEN environment variable to raise it. Never hard-code a token in a program.

import .http as http
import .json as json

muts gh_ready = false
muts gh_titles = []
muts gh_details = []
muts gh_numbers = []
muts gh_urls = []

fn setup() {
    if (gh_ready) { ret }
    gh_ready = true
    lt from_env = gs_env_get("GITHUB_TOKEN")
    if (from_env != "") { http::set_bearer(from_env) }
}

pub fn set_token(p_token: string) {
    gh_ready = true
    http::set_bearer(p_token)
}

// Why the last call failed. GitHub answers 404 for private repositories and 403 when the
// anonymous rate limit is reached; the runtime hides the status, so both look the same.
pub fn error(): string {
    ret "GitHub n'a pas répondu : réseau coupé, dépôt privé ou limite de débit anonyme. Définis GITHUB_TOKEN pour t'authentifier."
}

fn api(p_path: string): bool {
    setup()
    ret http::get_json("https://api.github.com" + p_path)
}

fn clear_table() {
    gh_titles = []
    gh_details = []
    gh_numbers = []
    gh_urls = []
}

// ---- Tables ---------------------------------------------------------------------------

pub fn titles(): array { ret gh_titles }
pub fn details(): array { ret gh_details }
pub fn numbers(): array { ret gh_numbers }
pub fn urls(): array { ret gh_urls }

fn short(p_text: string, p_limit: int): string {
    if (p_text.len() <= p_limit) { ret p_text }
    ret gs_string_slice(p_text, "1", "" + p_limit) + "…"
}

// Repositories matching a query: titles "owner/name", details with stars and description.
pub fn search_repos(p_query: string): bool {
    clear_table()
    if (!api("/search/repositories?per_page=30&q=" + http::encode(p_query))) { ret false }
    lt count = json::count("items")
    muts k = 0
    while (k < count) {
        lt at = "items." + k
        gh_titles = gh_titles.push(json::get(at + ".full_name"))
        gh_details = gh_details.push("★ " + json::get(at + ".stargazers_count") + "  " + short(json::get_or(at + ".description", ""), 70))
        gh_numbers = gh_numbers.push(json::get_int(at + ".stargazers_count"))
        gh_urls = gh_urls.push(json::get(at + ".html_url"))
        k = k + 1
    }
    ret true
}

// Issues and pull requests of a repository (state: open, closed or all).
pub fn issues(p_repo: string, p_state: string): bool {
    clear_table()
    if (!api("/repos/" + p_repo + "/issues?per_page=30&state=" + p_state)) { ret false }
    lt count = json::count("")
    muts k = 0
    while (k < count) {
        lt at = "" + k
        muts mark = "●"
        if (json::has(at + ".pull_request")) { mark = "⇄" }
        gh_titles = gh_titles.push(mark + " #" + json::get(at + ".number") + " " + json::get(at + ".title"))
        gh_details = gh_details.push("# " + json::get(at + ".title") + "\n\n*" + json::get(at + ".user.login") + " · " + json::get(at + ".state") + " · " + json::get(at + ".comments") + " commentaires*\n\n" + json::get_or(at + ".body", "(aucune description)"))
        gh_numbers = gh_numbers.push(json::get_int(at + ".number"))
        gh_urls = gh_urls.push(json::get(at + ".html_url"))
        k = k + 1
    }
    ret true
}

pub fn pulls(p_repo: string, p_state: string): bool {
    clear_table()
    if (!api("/repos/" + p_repo + "/pulls?per_page=30&state=" + p_state)) { ret false }
    lt count = json::count("")
    muts k = 0
    while (k < count) {
        lt at = "" + k
        gh_titles = gh_titles.push("⇄ #" + json::get(at + ".number") + " " + json::get(at + ".title"))
        gh_details = gh_details.push("# " + json::get(at + ".title") + "\n\n*" + json::get(at + ".user.login") + " · " + json::get(at + ".state") + " · `" + json::get(at + ".head.ref") + "` → `" + json::get(at + ".base.ref") + "`*\n\n" + json::get_or(at + ".body", "(aucune description)"))
        gh_numbers = gh_numbers.push(json::get_int(at + ".number"))
        gh_urls = gh_urls.push(json::get(at + ".html_url"))
        k = k + 1
    }
    ret true
}

pub fn commits(p_repo: string): bool {
    clear_table()
    if (!api("/repos/" + p_repo + "/commits?per_page=30")) { ret false }
    lt count = json::count("")
    muts k = 0
    while (k < count) {
        lt at = "" + k
        lt message = json::get(at + ".commit.message")
        lt sha = json::get(at + ".sha")
        gh_titles = gh_titles.push(short(sha, 7) + " " + short(first_line(message), 60))
        gh_details = gh_details.push("```\n" + message + "\n```\n\n*" + json::get(at + ".commit.author.name") + " · " + json::get(at + ".commit.author.date") + "*")
        gh_numbers = gh_numbers.push(k)
        gh_urls = gh_urls.push(json::get(at + ".html_url"))
        k = k + 1
    }
    ret true
}

fn first_line(p_text: string): string {
    lt total = p_text.len()
    muts k = 0
    while (k < total) {
        if (p_text[k] == "\n") { ret gs_string_slice(p_text, "1", "" + k) }
        k = k + 1
    }
    ret p_text
}

// Markdown summary of a repository ("" on failure).
pub fn summary(p_repo: string): string {
    if (!api("/repos/" + p_repo)) { ret "" }
    muts out = "# " + json::get("full_name") + "\n\n"
    out = out + json::get_or("description", "(pas de description)") + "\n\n"
    out = out + "| Étoiles | Forks | Tickets ouverts | Langage |\n|---|---|---|---|\n"
    out = out + "| " + json::get("stargazers_count") + " | " + json::get("forks_count") + " | " + json::get("open_issues_count") + " | " + json::get_or("language", "—") + " |\n\n"
    out = out + "Licence : " + json::get_or("license.spdx_id", "—") + "  ·  Branche : `" + json::get("default_branch") + "`  ·  Mis à jour : " + json::get("pushed_at") + "\n"
    ret out
}

// README of a repository as Markdown text ("" when there is none).
pub fn readme(p_repo: string): string {
    lt body = http::get_timeout("https://raw.githubusercontent.com/" + p_repo + "/HEAD/README.md", 30)
    ret body
}
