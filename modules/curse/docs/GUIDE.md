# Curse — guide complet

Curse est une bibliothèque d’interface terminal pour Goscript. Elle fournit les
widgets, le focus clavier, les événements, les calculs de layout, le buffer
d’écran et la boucle d’application.

## Importer Curse

Le fichier `__self__.gjs` est le point d’entrée du package. Il expose les
modules complets (`app`, `events`, `layout`, `screen`, `terminal`, `widgets`)
et des raccourcis pour l’API la plus courante. Un programme peut donc commencer
par un seul import :

```goscript
import curse

lt area = curse::rect(0, 0, 80, 24)
lt inner = curse::inset(area, 1, 2, 1, 2)
lt title = curse::label("Mon application")
```

Les appels à plat comme `curse::inset` sont des alias de `layout::inset`.
Goscript appelle les fonctions et sous-modules avec `::` :
`curse::layout::inset(...)`, `curse::widgets::input(...)` ou
`curse::terminal::size()`. Les alias à plat donnent un accès direct aux
fonctions les plus utilisées, par exemple `curse::inset(...)`.

Pour les programmes interactifs, il faut lancer avec le runtime Goscript qui
inclut les primitives `curse_host_*` et avec un terminal POSIX :

```sh
GOSCRIPT_SHARE_DIR=../goscript/lib ../goscript/build/bin/gd main.gjs
```

## Première application

```goscript
import curse

lt root = curse::column([
    curse::label("Carnet de notes"),
    curse::id(curse::input("Titre"), "title"),
    curse::id(curse::button("Enregistrer"), "save"),
    curse::id(curse::label(""), "status"),
    curse::label("Tab change le focus ; q quitte")
])

fn on_event(event, root): bool {
    if (event[0] == "key" && event[1] == 113 && !curse::input_focused()) { ret false }
    if (event[0] == "action" && event[4] == "save") {
        curse::set_text("status", "Enregistré : " + curse::text_of("title"))
    }
    ret true
}

curse::run(root, on_event)
```

Les widgets sont décrits par des tableaux imbriqués, compilés une fois par `run`,
puis retrouvés **par identifiant** (`curse::id(widget, "nom")`). Goscript copie les
tableaux par valeur : modifier la variable utilisée pour construire l’arbre ne
modifie pas l’interface, d’où les fonctions `set_text`, `text_of`, `checked`,
`selected`… qui agissent sur l’interface en cours d’exécution.

L’exemple interactif complet avec boutons actifs, champ texte, compteur et
message personnalisé est [`examples/complete.gjs`](../examples/complete.gjs).
Il utilise seulement `import curse` puis les fonctions racine sous la forme
`curse::nom(...)`, sans importer les sous-modules. Lance-le depuis le dépôt :

```sh
GOSCRIPT_SHARE_DIR=../goscript/lib ../goscript/build/bin/gd examples/complete.gjs
```

Le tableau de bord livré avec le paquet se lance aussi comme un module :

```sh
gd -c curse
```

Depuis le répertoire du projet, `sudo golem install --local .` installe le
paquet et ses dépendances dans `/usr/local/share/goscript`, puis crée la
commande `/usr/local/bin/curse`. Le manifeste choisit `main.gjs` avec `entry`
et nomme la commande générée avec `command`.

`run` active le terminal brut et l’écran alternatif, place le focus sur le
premier contrôle, dessine l’interface, puis traite les événements. Le terminal
est restauré lorsque la boucle se termine ou lorsqu’un callback ou rendu lève
une erreur. `q` n’est pas une touche de sortie réservée par Curse : l’exemple
choisit de quitter avec `q` quand un champ de saisie n’a pas le focus. Ctrl+C
produit directement un événement `quit` et arrête la boucle.
La cadence maximale par défaut est de 60 FPS (`curse::run_at(root, callback, fps)`
permet 1 à 240) ; une image sans changement n’émet aucun octet. Les caractères UTF-8 sont
assemblés avant leur insertion dans le champ de saisie.

## Alias courts à la racine

Ces fonctions sont disponibles comme `curse::nom(...)` après `import curse`.

| Fonction | Module source | Description |
|---|---|---|
| `run(root, on_event)` | `app::run` | Lance l’application interactive (moteur `ui`). |
| `rect(left, top, width, height)` | `layout::rect` | Crée `[x, y, largeur, hauteur]`. |
| `split_horizontal(area, first_width)` | `layout::split_horizontal` | Partage un rectangle gauche/droite. |
| `split_vertical(area, first_height)` | `layout::split_vertical` | Partage un rectangle haut/bas. |
| `center(area, width, height)` | `layout::center` | Centre une zone, limitée à `area`. |
| `inset(area, top, right, bottom, left)` | `layout::inset` | Réduit une zone depuis ses bords. |
| `label`, `paragraph`, `button`, `input`, `checkbox`, `progress`, `separator`, `vseparator`, `spacer`, `list`, `tabs`, `box`, `pad`, `column`, `row` | `ui::*` | Constructeurs de widgets (voir ci-dessous). |
| `id`, `fixed`, `flex`, `align`, `border`, `with_style`, `checked_by_default`, `with_value` | `ui::*` | Modifient un widget et le retournent. |
| `set_text`, `text_of`, `set_progress`, `progress_of`, `set_checked`, `checked`, `set_items`, `item_count`, `item_at`, `selected`, `selected_text`, `set_selected`, `set_style` | `ui::*` | Lisent/modifient l’interface en cours, par identifiant. |
| `focus_id`, `focused_id`, `is_focused(id)`, `input_focused()`, `focus_next()`, `focus_previous()` | `ui::*` | Focus. |
| `request_redraw()`, `text_width(text)`, `wrap(text, width)` | `ui::*` | Utilitaires. |
| `rgb`, `use_theme`, `bold`, `dim`, `italic`, `underline`, `reverse` | `style::*` | Couleurs, attributs et thèmes. |
| `run_at(root, on_event, fps)`, `run_legacy(root, on_event)` | `app::*` | Cadence choisie ; ancien moteur. |
| `poll(timeout_ms)` | `events::poll` | Attend un événement clavier ou terminal. |
| `decode_byte(key_code, timeout_ms)` | `events::decode_byte` | Convertit un octet en événement. |

Les noms racine liés au terminal et au buffer sont préfixés afin d’éviter les
collisions. Les alias disponibles sont `terminal_width`, `terminal_height`,
`terminal_size`, `terminal_start`, `terminal_stop`, `terminal_clear`,
`terminal_show_cursor`, `terminal_hide_cursor`, `terminal_reset_style`,
`terminal_move_to`, `terminal_write`, `terminal_flush`, `terminal_write_frame`,
`terminal_take_resize`, `terminal_truecolor`, `terminal_color256`,
`terminal_unicode`, `terminal_utf8_length`, `terminal_cell_width`,
`terminal_read_byte`, `terminal_read_utf8_char`, `terminal_now_ms`,
`screen_create`, `screen_width`, `screen_height`,
`screen_begin_frame`, `screen_invalidate`, `screen_cell`, `screen_put`,
`screen_put_text`, `screen_build_frame` et `screen_present`. Les mêmes fonctions
sont également regroupées sous les modules documentés ci-dessous.

## Layout

Une zone est un tableau `[x, y, width, height]`. Les dimensions négatives des
splits et de `center` sont ramenées à zéro ; les zones produites restent dans
les limites de la zone donnée.

```goscript
lt whole = curse::rect(0, 0, 80, 24)
lt panes = curse::split_horizontal(whole, 24)
lt sidebar = panes[0]
lt content = panes[1]
lt padded = curse::inset(content, 1, 2, 1, 2)
lt dialog = curse::center(whole, 40, 8)
```

Fonctions disponibles sous `curse::layout` :

- `rect(left, top, width, height)`
- `split_horizontal(area, first_width)`
- `split_vertical(area, first_height)`
- `center(area, width, height)`
- `inset(area, top, right, bottom, left)`

`column` donne la hauteur naturelle aux enfants et les place les uns sous les
autres ; les lignes et colonnes imbriquées sont mesurées récursivement. `row`
partage sa largeur entre ses enfants. Les widgets ne dessinent rien si leur
rectangle a une largeur ou une hauteur nulle. Le rendu texte est écrêté aux
limites de son rectangle.

## Widgets et saisie

| Constructeur | Rôle | Touches / souris |
|---|---|---|
| `label(text)` | Une ligne de texte (`align` : 0 gauche, 1 centre, 2 droite). | |
| `paragraph(text)` | Texte avec retour à la ligne automatique (`\n` force un saut). | |
| `button(text)` | Bouton. Émet `["action", 0, 0, 0, id]`. | Entrée / Espace / clic |
| `input(placeholder)` | Champ texte qui défile ; Entrée émet `["action", 13, 0, 0, id]`. | ←→ Home End Backspace Delete, Ctrl+U/K, clic |
| `checkbox(text)` | Case à cocher. Émet `["change", 0 ou 1, 0, 0, id]`. | Entrée / Espace / clic |
| `progress(percent)` | Barre de progression 0–100 (`set_progress`). | |
| `list(items)` | Liste défilante avec barre de défilement. Déplacement : `["change", index, 0, 0, id]`, Entrée : `["action", index, 0, 0, id]`. | ↑↓ Home End PgUp PgDn, clic, molette |
| `tabs(titles, pages)` | Onglets ; seule la page active est affichée. Émet `change`. | ←→ Home End, clic sur le titre |
| `box(title, child)` | Cadre avec titre (`border` : 0 arrondi, 1 simple, 2 double, 3 épais) ; il s’illumine quand il contient le focus. | |
| `pad(n, child)` | Marge de n cellules. | |
| `separator()`, `vseparator()`, `spacer()` | Trait horizontal, trait vertical (largeur 1), espace vide. | |
| `column(children)`, `row(children)` | Conteneurs. | |

Tab / Maj+Tab changent le focus. Dimensions : dans une colonne, un enfant prend
sa hauteur naturelle ; dans une ligne, les enfants se partagent la largeur à
parts égales. `fixed(widget, n)` impose n cellules sur l’axe principal et
`flex(widget, poids)` répartit l’espace restant selon le poids.

```goscript
lt root = curse::column([
    curse::label("Fichiers"),
    curse::flex(curse::box("Liste", curse::id(curse::list(["a.gjs", "b.gjs"]), "files")), 1),
    curse::row([
        curse::flex(curse::id(curse::input("Rechercher…"), "query"), 1),
        curse::fixed(curse::id(curse::button("OK"), "ok"), 8)
    ]),
    curse::id(curse::progress(40), "gauge")
])
```

Styles : `with_style(widget, fg, bg, attributs)` (ou `set_style(id, …)` à
l’exécution) ; `-2` conserve la valeur du thème. Couleurs : `-1` défaut,
`0..15` ANSI, `16..255` palette, `rgb(r, g, b)` 24 bits (repli automatique sur
256 couleurs si `terminal_truecolor` est faux via `palette::set_truecolor`).
Attributs (masque) : `bold` 1, `dim` 2, `italic` 4, `underline` 8, `reverse` 16.
Thèmes : `use_theme("dark" | "light" | "ocean" | "terminal" | "mono")`.

Les anciens widgets en tableaux restent disponibles sous `curse::widgets` avec
`curse::run_legacy`. Pour les performances et les pièges de Goscript, voir
[PERFORMANCE.md](PERFORMANCE.md).

## Événements et callback

Le callback de `run` a la forme `on_event(event, root)` et doit retourner un
booléen : `true` continue la boucle, `false` l’arrête. La forme de l’événement
est :

```text
[type, key_code, width, height, text]
```

Types :

- `"key"` : touche clavier. `text` vaut le caractère ASCII imprimable ou `""`.
- `"resize"` : dimensions terminal dans `width` et `height`.
- `"timeout"` : aucune touche durant le délai de poll. Le callback est appelé
  pour permettre les animations ou mises à jour périodiques.
- `"quit"` : Ctrl+C. La boucle s’arrête sans appeler le callback.
- `"closed"` : l’entrée terminal est fermée. La boucle s’arrête également.
- `"start"` : envoyé une fois, après le chargement de l’interface (initialiser focus, listes…).
- `"mouse"` : `[mouse, bouton, x, y, genre]` ; genre `press`, `release`, `drag` ou `wheel` (bouton 64 haut / 65 bas).
- `"action"` / `"change"` : produits par les widgets, voir le tableau ci-dessus (`event[4]` = identifiant).
- `"unknown"` : séquence d’échappement non décodée.

Codes spéciaux : haut `1001`, bas `1002`, droite `1003`, gauche `1004`, Home
`1005`, End `1006`, Delete `1007`, Page Up `1008`, Page Down `1009`, Maj+Tab
`1010`, Insert `1011`, F1–F12 `1101`–`1112`. Les touches
ASCII gardent leur code habituel (`q` vaut `113`). Chaque poll renvoie un nouveau
tableau événement, que le callback peut conserver.

Exemple de callback :

```goscript
fn on_event(event, root): bool {
    if (event[0] == "resize") {
        // event[2] = largeur, event[3] = hauteur
    }
    if (event[0] == "key" && event[1] == 113) { ret false }
    ret true
}
```

API du module `curse::events` : `poll(timeout_ms)` et `decode_byte(key_code,
timeout_ms)`.

## Buffer d’écran

Pour un rendu personnalisé, construis un buffer de cellules et soumets-le au
terminal :

```goscript
lt frame = curse::screen_create(80, 24)
curse::screen_begin_frame(frame)
curse::screen_put_text(frame, 2, 1, "Salut", 20, -1, -1, 0)
curse::screen_present(frame)
```

La largeur est exprimée en cellules terminal, pas en octets. Les caractères
UTF‑8 à largeur nulle ou double sont pris en compte lors du dessin. `begin_frame`
remet le contenu courant à l’état vide ; `present` compare les cellules à la
frame précédente et n’écrit que les différences. Après un changement de
dimensions, crée un buffer neuf ou appelle `curse::screen::invalidate` pour forcer le
prochain rendu.

Le module complet `curse::screen` expose :

- `create(width, height)`, `width(buffer)`, `height(buffer)`
- `begin_frame(buffer)`, `invalidate(buffer)`, `cell(buffer, x, y)`
- `put(buffer, x, y, glyph, foreground, background, attributes, cell_width)`
- `put_text(buffer, x, y, text, max_width, foreground, background, attributes)`
- `build_frame(buffer)`, `present(buffer)`

Couleurs `-1` = couleur terminal par défaut, `0..7` = 8 couleurs de base,
`8..15` = variantes lumineuses, `16..255` = palette 256 couleurs. L’attribut
`1` active le gras ; `0` le désactive.

## Terminal bas niveau

Pour les cas qui ne passent pas par `run`, le module `curse::terminal` expose :

- `width()`, `height()`, `size()`
- `start()`, `stop()` : entrée/sortie du mode interactif et de l’écran alternatif
- `clear()`, `show_cursor()`, `hide_cursor()`, `reset_style()`, `move_to(x, y)`
- `write(text)`, `flush()`, `write_frame(frame)`
- `take_resize()`, `truecolor()`, `color256()`, `unicode()`
- `utf8_length(text, byte_offset)`, `cell_width(text, byte_offset)`
- `read_byte(timeout_ms)` : `-1` pour timeout, valeur inférieure à `-1` pour fermeture
- `read_utf8_char(timeout_ms)` : lit un caractère UTF-8 complet, ou une chaîne vide au timeout

`run` gère le cycle de vie du terminal automatiquement. N’appelle pas `start` ou
`stop` depuis le callback de cette boucle.

Les mêmes fonctions sont disponibles en raccourcis `curse::terminal_width()`,
`curse::terminal_size()`, `curse::terminal_start()`, `curse::terminal_stop()`,
`curse::terminal_clear()`, `curse::terminal_move_to(...)`, `curse::terminal_write(...)`,
`curse::terminal_flush()`, `curse::terminal_truecolor()`,
`curse::terminal_color256()` et `curse::terminal_unicode()`.

## Markdown

`curse::markdown(texte)` affiche du Markdown dans une zone défilante (↑↓, PgUp/PgDn,
Home/End, `j`/`k`, molette ; focusable). Pris en charge : titres `#`, paragraphes
avec retour à la ligne, `**gras**`, `*italique*`, `~~barré~~`, `` `code` ``, liens et images
(affichés comme texte), citations `>`, listes `-` `*` `1.` imbriquées et cases `[x]`,
blocs ``` de code, règles `---`, tableaux, balises HTML ignorées. Les couleurs suivent le
thème. `curse::set_text(id, nouveau_texte)` remplace le document.

```goscript
lt root = curse::box("README", curse::id(curse::markdown("# Titre\n\nUn **texte**."), "doc"))
```

Le moteur est aussi utilisable seul : `curse::markdown_engine::render(texte, largeur)`
renvoie les lignes stylées.

## Onglets : `curse::onglet`

| Appel | Aspect |
|---|---|
| `onglet::haut(titres, pages)` | titres soulignés, séparés par `│` |
| `onglet::boite(titres, pages)` | titre actif entre `[crochets]` |
| `onglet::pilules(titres, pages)` | titre actif sur fond d’accent |
| `onglet::lateral(titres, pages)` | titres dans une barre latérale (↑↓) |
| `onglet::etapes(titres, pages)` | étapes numérotées `1 › 2 › 3` |
| `onglet::assistant(id, titres, pages)` | étapes + boutons Précédent / Suivant |

Aides : `actif(id)`, `choisir(id, i)`, `titre(id, i, texte)`, `badge(id, i, base, n)`
(« Issues (12) »). Pour l’assistant, appelez dans `on_event` :
`if (curse::onglet::suivre(event, "wiz")) { curse::onglet::rafraichir("wiz") }` puis
`if (curse::onglet::termine(event, "wiz")) { ... }` (vrai une fois, après « Terminer »).
Tous les onglets envoient `["change", index, 0, 0, id]` et se pilotent au clavier et à la souris.

## Applications connectées : `curse::http`, `curse::json`, `curse::github`

- `http::get(url)`, `post`, `put`, `patch`, `delete`, `post_json`, `get_json(url)` (récupère et
  analyse du JSON), `set_bearer(token)`, `encode(texte)` (pourcentage UTF-8), `ok()`, `error()`.
  C’est la même couche que `httplib` (les fonctions `gs_http_*` du runtime, qui lancent `curl`),
  sans dépendance de paquet. Les appels **bloquent** : écrivez « Chargement… » puis appelez
  `curse::redraw_now()` avant la requête. Le runtime renvoie `""` en cas d’échec et ne donne pas
  le code HTTP.
- `json::parse(texte)` charge un document (un seul à la fois) ; `get("a.b.0.c")`, `get_int`,
  `get_bool`, `get_or`, `has`, `count`, `keys`, `type_of`, `values("items", "name")`
  (un champ de chaque élément d’un tableau), `quote(texte)`. Prévoyez ~12 ms par Ko analysé.
- `github::search_repos(q)`, `issues(repo, etat)`, `pulls(repo, etat)`, `commits(repo)`,
  `summary(repo)`, `readme(repo)` remplissent les tableaux `titles()`, `details()`, `urls()`.
  Définissez `GITHUB_TOKEN` (limite anonyme : 60 requêtes/h ; dépôts privés) ou
  `github::set_token(...)`. Ne mettez jamais un token dans un fichier du dépôt.

`examples/ghcurse.gjs` est un client GitHub complet : recherche, README rendu en Markdown,
tickets, pull requests, commits, onglets latéraux.

## Couleurs

Une couleur est un entier : `-1` défaut, `0..255` palette, `rgb(r,g,b)` 24 bits (repli auto
sur 256 couleurs si `palette::set_truecolor(false)`). Outils : `hex("#ff8800")`,
`color("orange")` (noms : black red green yellow blue magenta cyan white gray orange amber
pink purple teal lime gold navy brown, ou un hexadécimal), `mix(a, b, pourcent)`, `lighten`,
`darken`, `contrast(fond)` (noir ou blanc lisible). `gradient(progress(80), vert, rouge)`
dégrade une barre. Thèmes : `dark light mono ocean terminal dracula nord gruvbox solarized
github` ; `define_theme(nom, accent, sur_accent, discret, bordure, succès, alerte, danger,
texte)` en ajoute ; `theme_names()` les liste ; `use_theme(nom)` change l’aspect en direct.

## Classification et stabilité

Chaque widget a une classe (`curse::widget_class(kind)`, `curse::widget_kinds(classe)`) :
`container` (column row box pad tabs), `control` (button input checkbox list markdown) et
`display` (label paragraph progress separator spacer). Voir [ARCHITECTURE.md](ARCHITECTURE.md).

Garde-fous : `run` refuse une interface invalide (type inconnu, identifiant en double ;
`curse::problems()` les liste) avant de toucher au terminal ; sous 20×5 cellules un message
remplace l’interface (`set_minimum_size(l, h)`) ; un widget masqué par un changement d’onglet
perd le focus proprement ; les identifiants inconnus sont ignorés ; le terminal (souris,
curseur, écran alternatif) est toujours restauré, même sur erreur ; la mémoire des listes est
compactée automatiquement.

## Limites connues

- Les modificateurs (Ctrl/Alt/Maj) des flèches ne sont pas distingués ; les
  graphèmes emoji composés ne sont pas entièrement gérés.
- Un seul focus par interface ; pas encore de fenêtres flottantes ni de
  sélection de texte à la souris.
- L’interpréteur Goscript est lent : le moteur ne repeint que ce qui change.

## Développement

Depuis le dépôt Curse, `make test` lance les vérifications non interactives avec
le Goscript local. `make test-pty` joue Curse Studio dans un pseudo-terminal (nécessite `pyte`). Les exemples sont dans `examples/` et `main.gjs`.
