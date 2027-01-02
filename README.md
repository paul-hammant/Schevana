# Schevana in Aether

A desktop in one window, its eighteen apps and its seventeen looks, in
[Aether](https://github.com/aether-lang-dev/aether) on
[aether-ui](https://github.com/aether-lang-dev/aether-ui): windows that overlap,
each with its title turned up its left side like a book's spine; two bars, a
launcher, and a REPL that acts on it all. Two fifths of it was written by a
program that reads the original's Scheme, and what the two compute and draw is
compared line by line.

![Four apps on the desktop: Rings, Tasks, the REPL and Life](desktop.png)

**What was lost:** Schevana can be rewritten while it runs, any part of it, from
its own REPL, and has no build step. This is built ahead: its REPL, a smaller Scheme
called [Schaeme](lib/schaeme/README.md), scripts the desktop but can't redefine it,
and a change to the desktop takes a minute and a quarter to build, or 22 seconds by
`./build.sh --quick`. (That is the price of leaving Chez, and not of being native,
which an app in Chez can be too.)

**What was gained:** one program, on GTK or a Mac's own toolkit, with no Chez or SDL
to install. With a Clock and a REPL open it takes 190 MB where Schevana takes 315,
and at rest an eighth of the processor's time. (Both on one Linux machine whose GPU
is software, which the second depends on.) It starts as fast, and is about as big on
disk. Schaeme can be [linked into a C program](lib/schaeme/README.md#from-c), as a
library of 1.4 MB. And Aether, aether-ui and ae3d are the better for it, as what the port lacked
was added there.

What Schevana is, and what each app is for, is on the
[`main` branch](https://github.com/paul-hammant/Schevana-port/tree/main):
its [README](https://github.com/paul-hammant/Schevana-port/blob/main/README.md),
its [guide](https://github.com/paul-hammant/Schevana-port/tree/main/docs) and its
[demos](https://github.com/paul-hammant/Schevana-port/tree/main/demo). It is by
Pavel Uvarov, in Chez Scheme.

## The apps

<!-- the apps: tools/readme.py writes these rows -->

| Port | Screenshots | What of the port it uses | Checked | Original |
|---|---|---|---|---|
| [Tasks](tasks/) | 2 | Board, table and tree on canvases, dialogs, a calendar; its backlog translated | 3,541 lines, 32 specs, driven | [tasks.sls](https://github.com/paul-hammant/Schevana-port/blob/main/schevana/apps/tasks.sls) |
| [REPL](repl/) | 2 | Schaeme, a Scheme in Aether; a text editor drawn in bitmap fonts, completion | 7,171 lines, 137 specs, driven | [repl.sls](https://github.com/paul-hammant/Schevana-port/blob/main/schevana/apps/repl.sls) |
| [Settings](settings/) | 3 | Every style in small, a color editor; the options translated | 6,268 lines, 18 specs, driven | [settings.sls](https://github.com/paul-hammant/Schevana-port/blob/main/schevana/apps/settings.sls) |
| [Monitor](monitor/) | 2 | Charts and a profiler of the desktop's own frames | 702 lines, 29 specs, driven | [monitor.sls](https://github.com/paul-hammant/Schevana-port/blob/main/schevana/apps/monitor.sls) |
| [Environments](environments/) | 1 | Sandboxes, namespaces and threads of that Scheme, in a tree | 52 specs, driven | [envs.sls](https://github.com/paul-hammant/Schevana-port/blob/main/schevana/apps/envs.sls) |
| [Pipeline](pipeline/) | 2 | The screen's records by who drew them: played back, asked of a point, costed | 11 specs, driven | [pipeline.sls](https://github.com/paul-hammant/Schevana-port/blob/main/schevana/apps/pipeline.sls) |
| [Debug REPL](debug_repl/) | 1 | A socket for programs outside; what was running when a form failed, and a form among its variables | 76 specs, driven | [debug-repl.sls](https://github.com/paul-hammant/Schevana-port/blob/main/schevana/apps/debug-repl.sls) |
| [Clock](clock/) | 1 | A face declared part by part, by hand; the local time | 207 lines, 2 specs, driven | [clock.sls](https://github.com/paul-hammant/Schevana-port/blob/main/schevana/apps/clock.sls) |
| [Rings](rings/) | 1 | Six paints, translated once and run by the GPU, or by a crew of threads | 21,600 lines, 13 specs, driven | [rings.sls](https://github.com/paul-hammant/Schevana-port/blob/main/demo/rings.sls) |
| [Boids 3D](boids3d/) | 1 | A flock's shaders, translated; the GPU paints it and its evening sky | 11,246 lines, 13 specs | [boids3d.sls](https://github.com/paul-hammant/Schevana-port/blob/main/demo/boids3d.sls) |
| [Boids](boids/) | 1 | The flock's step, translated; sliders for its rules | 1,210 lines | [boids.sls](https://github.com/paul-hammant/Schevana-port/blob/main/demo/boids.sls) |
| [Life](life/) | 1 | Worklets on rows of the grid, translated | 2,011 lines, 3 specs | [life.sls](https://github.com/paul-hammant/Schevana-port/blob/main/demo/life.sls) |
| [Springies](springies/) | 1 | Masses, springs and a Runge-Kutta step, translated | 719 lines | [springies.sls](https://github.com/paul-hammant/Schevana-port/blob/main/demo/springies.sls) |
| [Sketch](sketch/) | 1 | A picture declared part by part, and its pointer, by hand | looked at | [sketch.sls](https://github.com/paul-hammant/Schevana-port/blob/main/demo/sketch.sls) |
| [Widgets](widgets/) | 1 | The whole widget kit on a page, by hand | 8,884 lines, driven | [widgets.sls](https://github.com/paul-hammant/Schevana-port/blob/main/demo/widgets.sls) |
| [Checklist](checklist/) | 1 | A to-do list of the kit's widgets, alone on the host's desktop or on Schevana's | 4 specs, driven | [window-demo.ss](https://github.com/paul-hammant/Schevana-port/blob/main/window-demo.ss) |
| [Fireflies](fireflies/) | 1 | A game's rules and its drawing, translated | 3,092 lines | [fireflies.sls](https://github.com/paul-hammant/Schevana-port/blob/main/games/fireflies.sls) |
| [Prism Relay](prism_relay/) | 1 | A puzzle's maker, its solver and the glass's paint, translated; the GPU paints it | 5,921 lines, 10 specs | [prism-relay.sls](https://github.com/paul-hammant/Schevana-port/blob/main/games/prism-relay.sls) |

<!-- so far -->

"Checked" says how many lines of what the app computes and draws are held to
Schevana's own, how many unit specs its parts have, and whether a spec drives it
on a screen ([CHECK.md](CHECK.md)).

## What is distinctive

**Scheme translates Scheme.** The parts where a slip would be hard to see
(simulations, puzzles, shaders, and how seventeen styles draw every frame and
button) aren't copied by hand. [`tools/aether.ss`](tools/aether.ss) reads
Schevana's libraries as data, works out the types from how values are used, and
writes Aether. This is a paint that Schevana compiles for the GPU:

**`demo/rings.sls`**

```scheme
           [a (dist px py (fl* 0.5 fw) (fl* 0.5 fh))]
           [b (dist px py mx my)]
           [v (fl* 0.25 (fl+ 2.0
                             (flsin (fl- (fl* k a) (fl* 4.0 t)))
                             (flsin (fl- (fl* k b) (fl* 4.0 t)))))])
      (rgb (fl* 0.6 v v) (fl+ 0.1 (fl* 0.7 v)) (fl+ 0.25 (fl* 0.75 v)))))
```

**`rings/rings.ae`**, as it was written

```aether
    a = dist(px, py, 0.5 * fw, 0.5 * fh)
    b = dist(px, py, mx, my)
    v = 0.25 * (2.0 + sin(k * a - 4.0 * t) + sin(k * b - 4.0 * t))
    return pixel_of(0.6 * v * v, 0.1 + 0.7 * v, 0.25 + 0.75 * v)
```

That one function is run by the GPU too: `rings.ae` is `@quotable`, and ae3d
writes it out in OpenGL's language, or Vulkan's ([Rings](rings/)).

**The rest is blocks.** What is written by hand is in the style of Aether's
[closures and builder DSL](https://github.com/aether-lang-dev/aether/blob/v0.1045.0/docs/closures-and-builder-dsl.md): an
app says what it is made of in a block, a line for each thing. (Schevana's
own are procedures that draw, each thing at its coordinates.)

**`clock/clock_face.ae`**

```aether
clock_face() -> *Face {
    return face() {
        dial()
        for minute in 0..60 { minute_mark(minute) }
        hour_hand()
        minute_hand()
        second_hand()
        center_pin()
        digits()
    }
}
```

Each line is a part that is kept, and drawn at whatever time and size there is then.
The app puts it in a window:

**`clock/app_clock.ae`**

```aether
open(p: *Pane) {
    least_size(p, 120, 140)
    face = clock_face()
    content(p) {
        surface() callback |w: float, h: float| { show(face, sch_clock.here().at, w, h) }
        each_second() callback { repaint(p) }
    }
}
```

The other apps are said the same way: their pictures, and their keys, tabs and tables.
This is all that Prism Relay draws over the glass, from the back to the front:

**`prism_relay/app_prism_relay.ae`**

```aether
    over = parts() {
        ground_here(g)
        chamber_dots(g)
        chamber_title(g)
        score(g)
        glass_here(g)
        banner(g)
        what_to_do(g)
    }
```

## Running it

```bash
./build.sh
```

```bash
build/schevana
```

It needs:

- [Aether](https://github.com/aether-lang-dev/aether) 0.1062.0 or later, with
  its `ae` on the path.
- git, with which the first build fetches aether-ui, ae2d and ae3d into `deps/`,
  at the commits that [`tools/deps.sh`](tools/deps.sh) names.
- On Linux GTK 4, as
  [aether-ui's README](https://github.com/aether-lang-dev/aether-ui/blob/0a8574ca30aa4d70d40d844e942115de16ddb9f3/README.md)
  says. On a Mac there is nothing more to have than what Aether wants: it has been
  run there by hand, and the checks only on Linux. Windows hasn't been tried.

F1 opens the launcher, F11 fills the screen, and F12 saves a picture of it in
the home folder, or in the one that `SCHEVANA_PICTURES` names. `build/schevana
Life "Boids 3D"` opens those apps, and `build/schevana --style mac` begins in
another style; Settings, or `(set-style! 'genera)` at the REPL, changes it at
any time. The look is kept in `~/.schevana-in-aether`; `SCHEVANA_LOOK` names
another file, or `none`.

The paints of Rings, Boids 3D and Prism Relay are drawn by the GPU with Vulkan,
which is Metal on a Mac (`(gpu)` at the REPL says),
or with OpenGL if the program is started with `--gpu opengl`. `--gpu off` has the
CPU draw them. None stands in for another: where there is no Vulkan their windows
say so, and what to start with.
`SCHEVANA_GPU` in the environment says the same. Pipeline's Memory says which it
is, and whether Vulkan's frames are shared with GTK or copied. To compare:

```bash
build/schevana --gpu opengl Rings "Boids 3D" Pipeline
```

An app runs by itself too, as a program of the host's desktop, with no Schevana
desktop around it: it fills the window, which has the app's title, in Adwaita's
look, light or dark as the desktop is, or in the style that `--style` names.
Ctrl+Q ends it. Schevana's four starters are here:

```bash
build/schevana --app Tasks
```

```bash
./prism-relay --style genera
```

```bash
./game-demo
```

```bash
./rings-demo
```

```bash
./window-demo.sh
```

## What is here

| Path | What it is |
|---|---|
| [`schevana.ae`](schevana.ae) | the program: which apps there are, and what opens first |
| `tasks/`, `repl/`, `rings/` and the rest | an app each: its window, what was translated for it, its page and its pictures |
| [`lib/`](lib/) | what they stand on: the desktop, the window manager, the kit, the styles, and [Schaeme](lib/schaeme/README.md), the REPL's Scheme ([what is in it](TRANSLATOR.md#what-is-written-by-hand)) |
| [`tools/`](tools/) | the translator, Schevana's own tree, the pictures and these pages' checks |
| [`tests/`](tests/) | the oracle, the unit specs and the desktop's |
| [`tools/deps.sh`](tools/deps.sh) | Fetches aether-ui, ae2d and ae3d, each at a commit of its upstream |
| [TODO.md](TODO.md) | what is left, and what the REPL's Scheme could become |
| [TRANSLATOR.md](TRANSLATOR.md) | how the Scheme is translated, and how to add to it |
| [CHECK.md](CHECK.md) | how it is checked, what that doesn't cover, and what differs from Schevana |
| [GAPS.md](GAPS.md) | what is still open in Aether and aether-ui |
| [AGENTS.md](AGENTS.md) | the rules that a change follows |

## How a port is checked

`tests/run.sh` runs five parts. The *translator* writes everything again and
finds it the same. The *oracle* runs Schevana's own libraries in Chez Scheme and
the ports in Aether through the same scenarios, and compares what they compute
and draw, line by line. *Unit* specs hold what was written by hand, with no
window. The *gpu* part holds the paints on this machine's GPU to the same
functions run on the CPU. The *desktop* specs drive the real program with presses, drags and keys.
[CHECK.md](CHECK.md) has the details, and what none of it covers.

## Branches

- `aether-port`: this. Nothing of Schevana's own tree is on it.
- [`main`](https://github.com/paul-hammant/Schevana-port/tree/main):
  Schevana as [its author](https://github.com/paveluv/Schevana) has it. Nothing
  of this port is on it.

## License

MIT, as Schevana is: [LICENSE](LICENSE). The fonts, looks and sources that
Schevana took from others keep their notices: [CREDITS.md](CREDITS.md).
