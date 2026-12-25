#!/usr/bin/env python3
"""Takes the pictures in the apps' READMEs, with no screen of its own.

    tools/shots.py            all of them
    tools/shots.py tasks life those of these apps

It starts the desktop on a virtual screen at twice the size, with what
SHOTS says, does its steps over AetherUIDriver's routes, and cuts out the
app's window by the place that the program gives for it, so nothing of the
driver's own is in the picture. It needs ./build.sh --driver, xvfb-run,
xdotool and ImageMagick. The tasks are the backlog that Schevana's demo has.
"""
import json, math, os, subprocess, sys, tempfile, time, urllib.parse, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCALE = 2
MARGIN = 5


class Desktop:
    """The running program, by the names that a screen reader hears."""

    def __init__(self, port):
        self.base = "http://127.0.0.1:%d" % port
        self.open = urllib.request.build_opener(urllib.request.ProxyHandler({})).open

    def get(self, path):
        with self.open(self.base + path, timeout=10) as r:
            return r.read()

    def post(self, path):
        with self.open(urllib.request.Request(self.base + path, method="POST"), timeout=10) as r:
            r.read()
        time.sleep(0.15)

    def widgets(self):
        return json.loads(self.get("/widgets"))

    def find(self, name):
        found = [w for w in self.widgets() if w.get("a11y_name", "").startswith(name)]
        if not found:
            raise SystemExit("no widget is called %r" % name)
        exact = [w for w in found if w["a11y_name"] == name]
        return (exact or found)[-1]

    # ---- the steps
    def wait(self, seconds):
        time.sleep(seconds)

    def key(self, *combos):
        for c in combos:
            self.post("/window/key?real=1&combo=" + urllib.parse.quote(c))

    def press(self, name):
        self.post("/widget/%d/focus" % self.find(name)["id"])
        self.key("space")
        time.sleep(0.4)

    def click(self, name, x, y):
        self.post("/canvas/%d/click?x=%d&y=%d" % (self.find(name)["canvas"], x, y))

    def press_in(self, window, key):
        """A key for a window, once it is in front."""
        frame = self.find("Frame of " + window)["id"]
        self.post("/widget/%d/drag?x=14&y=200&dx=0&dy=0" % frame)
        self.key(key)
        time.sleep(0.4)

    def run(self, *forms):
        """Says forms at the REPL."""
        for form in forms:
            typed = [w for w in self.widgets() if w.get("type") == "textarea"][-1]
            self.post("/widget/%d/focus" % typed["id"])
            self.post("/widget/%d/set_text?v=%s" % (typed["id"], urllib.parse.quote(form)))
            self.key("Return")
            time.sleep(0.3)

    def stroke(self, points):
        """Drags the pointer over the window in front's own canvas."""
        canvas = [w for w in self.widgets() if w.get("type") == "canvas" and w["w"] > 400
                  and not w.get("a11y_name")][-1]["canvas"]
        for i, (x, y) in enumerate(points):
            how = "click" if i == 0 else "move"
            self.get_quiet("/canvas/%d/%s?x=%d&y=%d" % (canvas, how, x, y))
        self.post("/canvas/%d/release?x=%d&y=%d" % (canvas, *points[-1]))

    def get_quiet(self, path):
        with self.open(urllib.request.Request(self.base + path, method="POST"), timeout=10) as r:
            r.read()


def spiral(cx, cy, turns, step):
    out = []
    for i in range(int(turns * 40)):
        a = i / 40 * 2 * math.pi
        out.append((cx + step * a * math.cos(a), cy + step * a * math.sin(a)))
    return out


def wave(x0, y0, w, high, times):
    return [(x0 + w * i / 80, y0 + high * math.sin(times * 2 * math.pi * i / 80)) for i in range(81)]


# The picture's file, the style, what is opened, the window that is shown (or
# "" for the whole desktop), and what is done first.
# Two processes, and Monitor to see them with.
BUSY = ["(spawn 'busy (lambda () (let l () (l))))",
        "(spawn 'nap (lambda () (sleep-ms 60000)))", "(monitor)"]

SHOTS = [
    ("desktop.png", "spine", ["Life", "Rings", "Tasks", "REPL"], "",
     lambda d: (d.press_in("Life", "h"), d.run("(map window-title (windows))", "(tile-windows!)"),
                d.wait(2))),
    ("boids/boids.png", "spine", ["Boids"], "Boids", lambda d: (d.press_in("Boids", "h"), d.wait(4))),
    ("boids3d/boids3d.png", "spine", ["Boids 3D"], "Boids 3D",
     lambda d: (d.press_in("Boids 3D", "h"), d.wait(6))),
    ("checklist/checklist.png", "adwaita", ["Checklist"], "Checklist", lambda d: d.wait(1)),
    ("clock/clock.png", "spine", ["Clock"], "Clock", lambda d: None),
    ("debug_repl/debug_repl.png", "spine", ["REPL"], "Debug REPL",
     lambda d: (d.run("(define (total xs) (if (null? xs) 0 (+ (car xs) (total (cdr xs)))))",
                      "(define (bill items) (total (map cadr items)))",
                      "(bill '((tea 3) (cake four)))", "(debug-repl)"), d.wait(1),
                d.run("(car xs)", "(number? (car xs))"), d.wait(1))),
    ("environments/environments.png", "spine", ["Environments"], "Environments",
     lambda d: (d.press("Fork…"), d.key("Up", "Up", "Return"), d.wait(1), d.press("Share…"),
                d.key("Return"), d.wait(1))),
    ("fireflies/fireflies.png", "spine", ["Fireflies"], "Fireflies", lambda d: d.wait(4)),
    ("life/life.png", "spine", ["Life"], "Life",
     lambda d: (d.press_in("Life", "h"), d.wait(3))),
    ("monitor/monitor.png", "spine", ["Clock", "REPL"], "Monitor",
     lambda d: (d.run(*BUSY), d.wait(4))),
    ("monitor/monitor_ticks.png", "spine", ["Clock", "REPL"], "Monitor",
     lambda d: (d.run(*BUSY), d.press("Flags"), d.press("Ticks"), d.wait(6))),
    ("pipeline/pipeline.png", "spine", ["Clock", "Pipeline"], "Pipeline",
     lambda d: (d.press("Drawers"), d.click("Picture", 70, 80), d.wait(1))),
    ("pipeline/pipeline_heat.png", "spine", ["Fireflies", "Pipeline"], "Pipeline",
     lambda d: (d.press("Heat"), d.wait(1))),
    ("prism_relay/prism_relay.png", "spine", ["Prism Relay"], "Prism Relay", lambda d: d.wait(1)),
    ("repl/repl.png", "spine", ["REPL"], "REPL — /",
     lambda d: d.run("(define (square x) (* x x))", "(map square '(1 2 3 4))",
                     "(map (lambda (p) (mix 'accent 'red p)) '(0 0.5 1))",
                     "(map window-title (windows))")),
    ("repl/repl_genera.png", "genera", ["REPL"], "REPL — /", lambda d: d.wait(1)),
    ("rings/rings.png", "spine", ["Rings"], "Rings", lambda d: d.wait(3)),
    ("settings/settings.png", "spine", ["Settings"], "Settings", lambda d: d.wait(1)),
    ("settings/settings_options.png", "spine", ["Settings"], "Settings",
     lambda d: (d.press("Options"), d.press("Window shadow in every style"),
                d.press("Accent in every style"), d.wait(1))),
    ("settings/settings_colors.png", "genera", ["Settings"], "Settings",
     lambda d: (d.press("Fonts"), d.press("Colors"), d.wait(1))),
    ("sketch/sketch.png", "spine", ["Sketch"], "Sketch",
     lambda d: (d.stroke(spiral(150, 170, 3, 6)), d.stroke([(74, 21)]),
                d.stroke(wave(270, 110, 230, 30, 3)), d.stroke([(124, 21)]),
                d.stroke(wave(270, 230, 230, 45, 2)), d.wait(0.5))),
    ("springies/springies.png", "spine", ["Springies"], "Springies",
     lambda d: (d.press_in("Springies", "h"), d.wait(2))),
    ("tasks/tasks.png", "spine", ["Tasks"], "Tasks", lambda d: d.wait(1)),
    ("tasks/tasks_mac.png", "mac", ["Tasks"], "Tasks",
     lambda d: (d.press("Tree"), d.wait(1))),
    ("widgets/widgets.png", "adwaita", ["Widgets"], "Widgets", lambda d: d.wait(1)),
]


def free_port():
    import socket
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def take(shot):
    """Runs on the virtual screen: see main."""
    path, style, opened, window, steps = shot
    port = free_port()
    env = dict(os.environ, AETHER_UI_TEST_PORT=str(port), SCHEVANA_LOOK="none",
               GDK_SCALE=str(SCALE))
    program = subprocess.Popen([ROOT + "/build/driven", "--style", style, *opened], env=env,
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        time.sleep(3)
        # keys reach the window once it has been clicked
        subprocess.run(["xdotool", "mousemove", "600", "8", "click", "1"], check=True)
        d = Desktop(port)
        steps(d)
        with tempfile.NamedTemporaryFile(suffix=".png") as whole:
            subprocess.run(["import", "-window", "root", whole.name], check=True)
            if window:
                frame = d.find("Frame of " + window)
                r = next(w for w in d.widgets() if w["id"] == frame["parent"])
                x, y, w, h = r["x"] - MARGIN, r["y"] - MARGIN, r["w"] + 2 * MARGIN, r["h"] + 2 * MARGIN
            else:
                bars = [w for w in d.widgets() if w.get("type") == "canvas" and w["w"] >= 1190]
                x, y, w = 0, min(b["y"] for b in bars), 1200
                h = max(b["y"] + b["h"] for b in bars) - y
            crop = "%dx%d+%d+%d" % tuple(int(SCALE * v) for v in (w, h, max(0, x), max(0, y)))
            subprocess.run(["convert", whole.name, "-crop", crop, "+repage", "-strip",
                            "-define", "png:compression-level=9", os.path.join(ROOT, path)], check=True)
        print(path)
    finally:
        program.terminate()
        program.wait()


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--one":
        take(next(s for s in SHOTS if s[0] == sys.argv[2]))
        return
    wanted = [s[0] for s in SHOTS
              if len(sys.argv) == 1 or os.path.dirname(s[0]) in sys.argv[1:] or s[0] in sys.argv[1:]]
    if not wanted:
        sys.exit("no picture is of %s" % " ".join(sys.argv[1:]))
    # three at once, each on a screen of its own
    subprocess.run(["xargs", "-P3", "-I{}", "xvfb-run", "-a", "-s", "-screen 0 2400x1700x24",
                    sys.executable, os.path.abspath(__file__), "--one", "{}"],
                   input="\n".join(wanted), text=True, check=True)


if __name__ == "__main__":
    main()
