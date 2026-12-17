#!/usr/bin/env python3
"""End-to-end check: runs the Curse Studio app in a pseudo-terminal, feeds keys and a
mouse click, and inspects the emulated screen. Needs `pip install pyte`.

    GOSCRIPT_DIR=../goscript python3 tests/pty_smoke.py
"""
import fcntl, os, pty, select, struct, sys, termios, time

try:
    import pyte
except ImportError:
    print("SKIP pty smoke test: pyte is not installed")
    sys.exit(0)

HERE = os.path.dirname(os.path.abspath(__file__))
CURSE = os.path.dirname(HERE)
GOSCRIPT = os.path.abspath(os.environ.get("GOSCRIPT_DIR", os.path.join(CURSE, "..", "goscript")))
GD = os.path.join(GOSCRIPT, "build", "bin", "gd")
COLS, ROWS = 100, 30


def session(keys, script=None):
    env = dict(os.environ, TERM="xterm-256color", LANG="C.UTF-8", LC_ALL="C.UTF-8",
               COLUMNS=str(COLS), LINES=str(ROWS), GOSCRIPT_SHARE_DIR=os.path.join(GOSCRIPT, "lib"))
    pid, fd = pty.fork()
    if pid == 0:
        os.chdir(os.path.dirname(CURSE))
        if script:
            os.execvpe(GD, [GD, os.path.join(os.path.basename(CURSE), script)], env)
        os.execvpe(GD, [GD, "-c", os.path.basename(CURSE)], env)
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", ROWS, COLS, 0, 0))
    screen = pyte.Screen(COLS, ROWS)
    stream = pyte.ByteStream(screen)

    def pump(seconds):
        end = time.time() + seconds
        while time.time() < end:
            ready, _, _ = select.select([fd], [], [], 0.05)
            if ready:
                try:
                    data = os.read(fd, 65536)
                except OSError:
                    return
                if not data:
                    return
                stream.feed(data)

    pump(3.0)
    shots = {"start": "\n".join(screen.display)}
    for name, data in keys:
        if data is not None:
            os.write(fd, data.encode())
            pump(0.4)
        shots[name] = "\n".join(screen.display)
    try:
        os.write(fd, b"\x03")
        pump(0.3)
        os.kill(pid, 9)
    except OSError:
        pass
    return shots


failed = 0


def check(name, ok):
    global failed
    print(("OK " if ok else "FAIL ") + name)
    if not ok:
        failed += 1


shots = session([
    ("typed", "Écrire des tests"),
    ("added", "\r"),
    ("select", "\t\t\x1b[B"),          # Tab to the add button, Tab to the list, Down
    ("toggled", "\r"),
    ("stats", "\x1b[<0;18;2M\x1b[<0;18;2m"),   # mouse click on the "Statistiques" tab
])
check("studio renders its title and tabs", "CURSE STUDIO" in shots["start"] and "Statistiques" in shots["start"])
check("list shows the initial tasks", "Découvrir Curse" in shots["start"])
check("typing + Enter adds a UTF-8 task", "Écrire des tests" in shots["added"])
check("activating a row toggles it", "[x] " in shots["toggled"])
check("mouse click switches the tab", "Terminées" in shots["stats"])

# Tabs, Markdown, colours and the wizard (offline example).
tour = session([
    ("markdown", "\x1b[C"),
    ("scrolled", "\t\x1b[6~"),
    ("assistant", "\x1b[Z\x1b[C\x1b[C"),
    ("typed", "\t\tZoé\t\t\r\r\r"),
], script="examples/onglets.gjs")
check("onglets: five tab looks on the first page", "[Un]" in tour["start"] and "1 Compte" in tour["start"] and "▌ Fichiers" in tour["start"])
check("markdown: widget shows the document", "Markdown dans Curse" in tour["markdown"] and "☑ tâche faite" in tour["markdown"])
check("markdown: PageDown scrolls the view", "Markdown dans Curse" not in tour["scrolled"])
check("wizard: reaches the last step with the typed name", "Projet « Zoé » créé." in tour["typed"] and "Terminer" in tour["typed"])
sys.exit(1 if failed else 0)
