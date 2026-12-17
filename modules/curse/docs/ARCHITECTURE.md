# Architecture de Curse

```
__self__.gjs            API publique : alias courts + modules (curse::onglet, curse::http, …)
main.gjs                Curse Studio (application de démonstration)
src/
  app.gjs               boucle d'application (run, run_at, redraw_now, run_legacy)
  core/                 bas niveau, sans widgets
    terminal.gjs        mode brut, taille, octets, souris, titre, curseur
    event.gjs           décodage clavier / souris / redimensionnement
    style.gjs           couleurs, attributs, thèmes, outils (hex, mix, contrast)
    text.gjs            mesure et découpe de texte en cellules
    layout.gjs          calculs de rectangles (API historique)
  ui/                   interface
    engine.gjs          moteur : arbre -> tableaux plats, focus, saisie, souris, rendu
    markdown.gjs        Markdown -> lignes stylées
    onglet.gjs          onglets prêts à l'emploi
  net/                  réseau
    http.gjs            GET/POST/... via les primitives du runtime (curl)
    json.gjs            analyseur et requêtes JSON
    github.gjs          client GitHub
  legacy/               ancien moteur par tampon de cellules et widgets en tableaux
tests/  examples/  docs/
```

Règle de dépendance : `core` ne dépend de rien ; `ui` dépend de `core` ; `net` est
indépendant de `ui` ; `app` relie `core` et `ui` ; `legacy` ne dépend que de `core`.
`modules/curse/` est la copie générée (`make sync`) que résout `import curse`.

## Classes de widgets

| Classe | Rôle | Widgets |
|---|---|---|
| `container` | contient et dispose d'autres widgets | `column` `row` `box` `pad` `tabs` |
| `control` | prend le focus et réagit aux entrées | `button` `input` `checkbox` `list` `markdown` |
| `display` | affiche seulement | `label` `paragraph` `progress` `separator` `spacer` |

`tabs` est un conteneur dont l'en-tête est aussi focusable. La classe pilote le moteur
(`is_container`, `is_focusable`) et est exposée par `curse::widget_class`.

## Pipeline d'une image

1. `load(arbre)` compile les tableaux imbriqués en tableaux plats (un tableau par
   propriété), valide (types inconnus, identifiants en double) et donne le focus.
2. Entrées : `handle_key` / `handle_mouse` modifient l'état et mettent en file des
   événements `action` / `change`.
3. `render(l, h)` : taille minimale -> correction du focus -> mise en page (`fixed`,
   `flex`, hauteur naturelle) -> peinture. Chaque widget compare une *signature*
   (géométrie, contenu, focus, style, thème) à la précédente : seuls les widgets modifiés
   émettent des séquences ; un conteneur repeint invalide ses descendants.

## Pourquoi des tableaux plats

Goscript copie les tableaux par valeur, ne peut pas insérer de tableau dans un tableau à
l'exécution, et copie le tableau interne à chaque accès `a[i][j]`. Voir
[PERFORMANCE.md](PERFORMANCE.md).
