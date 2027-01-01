#!/usr/bin/env python3
"""Keeps the READMEs true.

    tools/readme.py           writes the table of apps into README.md
    tools/readme.py --check   whether every page is right: the table, each
                              link, and each excerpt of code, which has to be
                              in the file that its line above names

A link to github.com/.../blob/main/... is looked up in Schevana's own
tree (tools/upstream.sh). An excerpt's "..." stands for what is cut.
"""
import os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
THEIRS = "https://github.com/paul-hammant/Schevana-port/%s/main/"

# the directory, the app's name, what of the port it stands on, the oracle's
# scenarios for it, the desktop's or unit specs, and the original
APPS = [
    ("tasks", "Tasks", "Board, table and tree on canvases, dialogs, a calendar; its backlog translated",
     ["boards", "cards", "tables"], ["tasks", "lanes", "suggestions", "desktop"], "schevana/apps/tasks.sls"),
    ("repl", "REPL", "Schaeme, a Scheme in Aether; a text editor drawn in bitmap fonts, completion",
     ["edit", "complete", "syntax", "floats", "schaeme"], ["schaeme", "rational", "r7rs", "malformed", "complete", "proc", "vat", "sweep", "undo", "desktop"], "schevana/apps/repl.sls"),
    ("settings", "Settings", "Every style in small, a color editor; the options translated",
     ["palettes", "hues", "controls"], ["looks", "saved", "desktop"], "schevana/apps/settings.sls"),
    ("monitor", "Monitor", "Charts and a profiler of the desktop's own frames",
     ["charts"], ["profile", "proc", "stalls", "desktop"], "schevana/apps/monitor.sls"),
    ("environments", "Environments", "Sandboxes, namespaces and threads of that Scheme, in a tree",
     [], ["env", "envs", "vat", "worklets", "desktop"], "schevana/apps/envs.sls"),
    ("pipeline", "Pipeline", "The screen's records by who drew them: played back, asked of a point, costed",
     [], ["records", "desktop"], "schevana/apps/pipeline.sls"),
    ("debug_repl", "Debug REPL", "A socket for programs outside; what was running when a form failed, and a form among its variables",
     [], ["wire", "schaeme", "copy", "desktop"], "schevana/apps/debug-repl.sls"),
    ("clock", "Clock", "A face declared part by part, by hand; the local time",
     ["clock"], ["clock", "desktop"], "schevana/apps/clock.sls"),
    ("rings", "Rings", "Six paints, translated once and run by the GPU, or by a crew of threads",
     ["rings"], ["shaders", "crew", "desktop"], "demo/rings.sls"),
    ("boids3d", "Boids 3D", "A flock's shaders, translated; the GPU paints it and its evening sky",
     ["boids3d", "rules"], ["shaders", "crew"], "demo/boids3d.sls"),
    ("boids", "Boids", "The flock's step, translated; sliders for its rules",
     ["boids", "rules"], [], "demo/boids.sls"),
    ("life", "Life", "Worklets on rows of the grid, translated",
     ["life"], ["crew"], "demo/life.sls"),
    ("springies", "Springies", "Masses, springs and a Runge-Kutta step, translated",
     ["springies"], [], "demo/springies.sls"),
    ("sketch", "Sketch", "A picture declared part by part, and its pointer, by hand",
     [], [], "demo/sketch.sls"),
    ("widgets", "Widgets", "The whole widget kit on a page, by hand",
     ["controls", "popups", "menus"], ["desktop"], "demo/widgets.sls"),
    ("checklist", "Checklist", "A to-do list of the kit's widgets, alone on the host's desktop or on Schevana's",
     [], ["checklist", "desktop"], "window-demo.ss"),
    ("fireflies", "Fireflies", "A game's rules and its drawing, translated",
     ["fireflies"], [], "games/fireflies.sls"),
    ("prism_relay", "Prism Relay", "A puzzle's maker, its solver and the glass's paint, translated; the GPU paints it",
     ["prism", "glass"], ["shaders"], "games/prism-relay.sls"),
]
BEGIN, END = "<!-- the apps: tools/readme.py writes these rows -->", "<!-- so far -->"


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return f.read()


def pictures(app):
    return len(re.findall(r"!\[", read(app + "/README.md")))


def lines_of(scenario):
    """How many lines the oracle holds a scenario to, or None if it hasn't run."""
    path = os.path.join(ROOT, "build", scenario + ".port")
    if not os.path.exists(path):
        return None
    with open(path, encoding="utf-8") as f:
        return sum(1 for _ in f)


def specs(names):
    """How many checks the unit specs named have."""
    return sum(len(re.findall(r"spec\.it\(", read("tests/unit/spec_%s.ae" % n)))
               for n in names if n != "desktop")


def checked(scenarios, names, before):
    out = []
    counts = [lines_of(s) for s in scenarios]
    if scenarios:
        if None in counts:   # what it said, until the oracle runs again
            out.append((re.search(r"([\d,]+ lines)", before) or re.match("()", "")).group(1) or "oracle")
        else:
            out.append("{:,} lines".format(sum(counts)))
    if specs(names):
        out.append("%d specs" % specs(names))
    if "desktop" in names:
        out.append("driven")
    return ", ".join(out) or "looked at"


def table():
    old = read("README.md")
    rows = []
    for app, title, stack, scenarios, names, original in APPS:
        before = next((l for l in old.split("\n") if l.startswith("| [%s](" % title)), "")
        rows.append("| [%s](%s/) | %d | %s | %s | [%s](%s%s) |" % (
            title, app, pictures(app), stack, checked(scenarios, names, before),
            os.path.basename(original), THEIRS % "blob", original))
    return "\n".join(rows)


def with_table():
    s = read("README.md")
    i, j = s.index(BEGIN), s.index(END)
    head = "\n| Port | Screenshots | What of the port it uses | Checked | Original |\n|---|---|---|---|---|\n"
    # the markers stand outside the table, or it would end at them
    return s[:i] + BEGIN + "\n" + head + table() + "\n\n" + s[j:]


def pages():
    out = [f for f in os.listdir(ROOT) if f.endswith(".md")]
    return sorted(out) + sorted(a[0] + "/README.md" for a in APPS)


def anchors(text):
    return {re.sub(r"[^\w\- ]", "", h.lower()).strip().replace(" ", "-")
            for h in re.findall(r"^#+ (.*)$", text, re.M)}


def check_links(page, theirs, wrong):
    text = read(page)
    prose = re.sub(r"```.*?```", "", text, flags=re.S)
    for target in re.findall(r"\]\(([^)\s]+)\)", prose):
        m = re.match(re.escape(THEIRS).replace("%s", "(?:blob|tree)") + r"([^#]*)", target)
        if m or target.rstrip("/") == (THEIRS % "tree").rstrip("/"):
            path = os.path.join(theirs, m.group(1) if m else "")
        elif re.match(r"[a-z]+:", target):
            continue
        else:
            file, _, anchor = target.partition("#")
            path = os.path.join(ROOT, os.path.dirname(page), file) if file else os.path.join(ROOT, page)
            if anchor and os.path.isfile(path) and anchor not in anchors(open(path, encoding="utf-8").read()):
                wrong.append("%s: no heading for %s" % (page, target))
        if not os.path.exists(path):
            wrong.append("%s: nothing at %s" % (page, target))


def check_excerpts(page, theirs, wrong):
    """**`path`** on the line before a block of code says where it is from."""
    for path, code in re.findall(r"\*\*`([^`]+)`\*\*[^\n]*\n+```\w*\n(.*?)```", read(page), re.S):
        for root in (ROOT, theirs):
            if os.path.isfile(os.path.join(root, path)):
                break
        else:
            wrong.append("%s: no file %s" % (page, path))
            continue
        whole = open(os.path.join(root, path), encoding="utf-8").read()
        at = 0
        for part in re.split(r"^ *\.\.\.\n", code, flags=re.M):
            found = whole.find(part, at)
            if found < 0:
                wrong.append("%s: an excerpt isn't in %s: %r" % (page, path, part[:60]))
                break
            at = found + len(part)


def main():
    if sys.argv[1:] == []:
        with open(os.path.join(ROOT, "README.md"), "r+", encoding="utf-8") as f:
            text = with_table()
            f.seek(0)
            f.write(text)
            f.truncate()
        return
    theirs = subprocess.check_output([ROOT + "/tools/upstream.sh"], text=True).strip()
    wrong = []
    if with_table() != read("README.md"):
        wrong.append("README.md: its table is not what tools/readme.py would write now")
    for page in pages():
        check_links(page, theirs, wrong)
        check_excerpts(page, theirs, wrong)
    print("\n".join(wrong) or "%d pages are right" % len(pages()))
    sys.exit(bool(wrong))


if __name__ == "__main__":
    main()
