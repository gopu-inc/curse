import curse

lt root = curse::column([
    curse::label("Curse — exemple minimal"),
    curse::id(curse::button("Dire bonjour"), "hello"),
    curse::id(curse::label(""), "greeting"),
    curse::label("Tab : naviguer · Entrée : activer · q : quitter")
])

fn on_event(event, root): bool {
    if (event[0] == "key" && event[1] == 113) { ret false }
    if (event[0] == "action" && event[4] == "hello") {
        curse::set_text("greeting", "Bonjour depuis Goscript !")
    }
    ret true
}

curse::run(root, on_event)
