# How the port is checked

```bash
tests/run.sh
```

That is all of it, some three minutes on four CPUs. `tests/run.sh oracle unit`
runs only the parts named. It wants what the build wants, and Chez Scheme 10 as
`scheme`, SDL 3, FreeType and fontconfig for Schevana's own core, and `xvfb-run`
where there is no display. What it makes goes to `build/`.

From the bottom of the pyramid up:

- **translator**: the written files are what the translator writes now.
- **unit**: what is written by hand and needs no window: the window manager, the
  board and where a dragged card lands, the Scheme and its environments, the
  profiler, the crew of threads, a month, notices, scroll bars, undo, the clock's
  words, recorded shapes, and the file that keeps the look.
- **oracle**: [`tests/oracle.ss`](tests/oracle.ss) runs Schevana's own libraries
  in Chez and prints what they compute and draw; [`tests/trace.ae`](tests/trace.ae)
  does the same with the ports; [`tests/compare.ss`](tests/compare.ss) holds the
  lists to each other, line by line. About 68,000 lines, over twenty-three
  scenarios.
- **gpu**: the paints on this machine's GPU, read back and held to the same
  functions run here. A byte may be off by three, as a GPU counts in halves of
  our digits, and one pixel in a hundred by more, where a paint changes at once.
  Where there is no GPU it says so.
- **desktop**: the real program, driven by presses, drags and keys: two specs,
  each with a desktop of its own, side by side. They have a clipboard of their
  own too, never the machine's.

`tools/readme.py --check` checks these pages: their links, that every excerpt of
code is in the file it names, and the table on the first page.

## Schevana's own tree

The translator and the oracle read it. [`tools/upstream.sh`](tools/upstream.sh)
checks it out, at the commit that the ports are of, as a git worktree in
`upstream/`, the first time it is needed; git ignores that directory. To use
another checkout:

```bash
SCHEVANA=/some/checkout tests/run.sh translator oracle
```

## What none of it covers

The oracle doesn't cover Springies' and Boids' own random kicks (Schevana draws
them in an order Scheme leaves open), the icons, the pixels that reach the
screen, or the apps' own code around the ports, which was looked at.

Only Linux with GTK 4 has been run, and only on a GPU that is software (Mesa's).

## What differs from Schevana

- The styles draw the windows' frames, the bars, the wallpaper, the menus,
  the toasts, the Tasks board, tables and trees, and the buttons, sliders,
  switches, tabs, drop-downs, fields, progress bars, radio buttons, banners,
  tooltips, dialogs and calendars, and set the palette
  and the text's size. Where a style has bitmap fonts (Genera, the CADR,
  Interlisp), the text in a field and in the REPL is drawn in them; a screen
  reader hears such a text's name and not what is in it, so the other styles
  keep the toolkit's; labels are drawn in them too, where their name is all
  they say. A page that scrolls has the toolkit's scroll bar.
  Medley's outside scroll bar stands inside, and a window can't be shaded up
  to its title.
- GNOME's launcher is the desktop's list of apps, not its grid.
- The REPL runs `sch_lisp`, not Chez: enough to open, move and paint windows
  and to define things, with no macros, libraries or live redefinition of the
  system. Its environments are of Schevana's kinds: a sandbox, a private and a
  pure namespace have Scheme and what is shared with them, and none changes
  what it was given. A thread's environment has Scheme alone: nothing can be
  shared with it. A REPL sends it text and gets text back, so a program can't
  send it a job as Schevana's `vat-send!` does, and there is no pool of threads
  to set the size of. A name is shared under itself, and the Debug REPL says a
  frame's variables but evaluates nothing in it.
- A form is a process, as in Schevana, and has a turn of some milliseconds
  between frames; but a window's own handlers are Aether's, with no watchdog to
  stop one that loops.
- The paints of Rings, Prism Relay and Boids 3D run on the GPU. The flock's own
  compute shaders, a step of it and each bird's place on the screen, still run
  on the CPU, on four threads.
  Boids 3D takes up to 2000 birds, not 4096.
- Settings has no typefaces to choose, no Overrides that hold in every style,
  no saving a style as a new one, and no Display or Paths tab. Of the
  behaviors it has the two that the port knows.
- Monitor tells a window's time by its events, timers, frames and drawing.
  What a control in it does, the toolkit's own work and the wait are one band,
  as nothing here can tell them apart. Late is past one and a half sixtieths
  of a second on any screen.
- Pipeline has a window's records, not the whole screen's, and no GPU to look
  into: no costs by drawer, no refreshes, no memory.
- Four of the backlog's tasks, whose descriptions Schevana reads from files,
  are left out.

What Aether and aether-ui made hard, and is still open, is in [GAPS.md](GAPS.md).
