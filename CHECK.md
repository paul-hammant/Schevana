# How the port is checked

```bash
tests/run.sh
```

That is all of it, some three minutes on four CPUs. `tests/run.sh oracle unit`
runs only the parts named. It wants what the build wants, and Chez Scheme 10 as
`scheme`, SDL 3, FreeType and fontconfig for Schevana's own core, and `xvfb-run`
and `xdotool`, for a pointer on a screen of its own. What it makes goes to `build/`.

From the bottom of the pyramid up:

- **translator**: the written files are what the translator writes now.
- **unit**: what is written by hand and needs no window: the window manager, the
  board and where a dragged card lands, the Scheme and its environments, the
  profiler, the crew of threads, notices, scroll bars, undo, the clock's
  words, recorded shapes, and the file that keeps the look.
  `linked` is a program in C that has Schaeme as a library.
- **oracle**: [`tests/oracle.ss`](tests/oracle.ss) runs Schevana's own libraries
  in Chez and prints what they compute and draw; [`tests/trace.ae`](tests/trace.ae)
  does the same with the ports; [`tests/compare.ss`](tests/compare.ss) holds the
  lists to each other, line by line. About 75,000 lines, over twenty-six
  scenarios.
- **gpu**: the paints on this machine's GPU, read back and held to the same
  functions run here. A byte may be off by three, as a GPU counts in halves of
  our digits, and one pixel in a hundred by more, where a paint changes at once.
  A step of Boids 3D's flock is held to the threads' the same way, number by
  number. It does so by Vulkan and then by OpenGL, and looks twice each time, as
  the toolkit may make a view's OpenGL anew while it runs. Where there is no GPU
  it says so.
- **desktop**: the real program, driven by presses, drags and keys: two specs,
  each with a desktop of its own, one of an app that runs alone, one of an app
  alone with controls in a window besides, one of an app with the whole screen, one of apps that fail (`tests/trouble.ae`), one dragged by a real pointer, as the driver's
  drags aren't measured by the toolkit, and two of the paints, by Vulkan and by
  OpenGL, which want a driver of each (Mesa's software ones will do), and one of
  what is said where there is no Vulkan, side by side. They have a clipboard of
  their own too, never the machine's.
  `spec_names` works it by the names of what is drawn, as a screen reader would,
  with no place on the screen in it.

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

The checks run on Linux with GTK 4 alone, and on a GPU that is software (Mesa's).
By hand it has been run besides on a real one, by Vulkan, and on a Mac, where the
paints are drawn by Metal. Windows hasn't been tried.

## What differs from Schevana

- The styles draw the windows' frames, the bars, the wallpaper, the menus,
  the toasts, the Tasks board, tables and trees, and the buttons, sliders,
  switches, tabs, drop-downs, fields, progress bars, radio buttons, banners,
  tooltips, dialogs and calendars, and set the palette
  and the text's size. Where a style has bitmap fonts (Genera, the CADR,
  Interlisp), the text in a field and in the REPL is drawn in them; a screen
  reader hears such a text's name and not what is in it, so the other styles
  keep the toolkit's; labels are drawn in them too, where their name is all
  they say.
- The REPL runs [`schaeme`](lib/schaeme/README.md), not Chez: a Scheme with [307
  of R7RS-small's 334 names](lib/schaeme/R7RS.md) and some of Chez's, which
  opens, moves and paints windows, and macros by `syntax-case`, but has no
  libraries and no live redefinition of the system. Its environments are of Schevana's kinds: a
  sandbox, a private and a pure namespace have Scheme and what is shared with
  them, and none changes what it was given. What is shared with a thread's
  environment is a copy of what it is then, where another's is live. A worklet
  is seen to be one by the names in its form, where Schevana asks Chez's
  expander, and may print, which goes nowhere. The Debug REPL has Schevana's
  socket for programs outside, and besides it shows what went wrong last, and
  evaluates among the variables of any procedure that was running.
- A form is a process, as in Schevana, and has a turn of some milliseconds
  between frames. `schaeme` evaluates with a machine that keeps its own stack,
  so a process is no thread: it is stopped between any two steps. A thread's
  environment has an actor, which does a slice of a form for each message it
  sends itself.
- The paints of Rings, Prism Relay and Boids 3D run on the GPU, and so does a
  step of the flock, as a pixel shader whose picture is the next flock. Each
  bird's place on the screen and the birds of each tile are worked out on the
  CPU, bird by bird: for 4096 of them that is under a millisecond a frame.
  Boids 3D takes up to 4096 birds where the GPU steps them, and 2000 where a
  crew of threads does.
- Settings' Display has the full screen alone: the toolkit has no scale of its
  own to set, and shows frames as it sees fit. There is no Paths tab, as a
  compiled program loads no libraries. A style that you save is kept with the
  rest of the look, not in a file of Scheme. All fifteen behaviors are there.
  The bell inverts what it flashes on GTK, and lays the text's color over it
  elsewhere.
- Monitor tells a window's time by its events, timers, frames and drawing.
  What a control in it does, the toolkit's own work and the wait are one band
  of a tick; its Stalls tab has the toolkit's own journal of what held its
  thread, which names a timer, a frame or its own work, and how long: of what
  took 25 ms or more, on any screen. The screen's rate is the toolkit's word for
  it, to the whole frame a second.
- Pipeline has the screen's records by drawer, but of a window of widgets only
  the frame, as the toolkit draws the rest. A drawer's time is its window's
  drawing; the frames and bars are the desktop's, in one. Its River is of the
  desktop's ticks, not of the screen's refreshes; only a paint that the GPU runs
  has a shader to show, and Memory is the program's own, not the GPU's. Its
  small screen draws the records again, so what a widget shows is in the loupe
  alone, which has the window's own pixels as they were when it was turned on or
  the screen was taken. There is no atlas of glyphs to look into: GTK keeps its
  own.
- An app that runs alone (`--app`) is in the toolkit's window, whose title bar
  is the host's, or GTK's where the host draws none; there Schevana draws its
  own, in its style.
- The file dialog's places are Home, the program's folder in place of Schevana's
  tree, your folder and the computer, and in its name Tab goes on as far as what
  is suggested agrees. The launcher has all that Schevana's does but "Reload
  sources", as a compiled program has none to load.
- A window whose code fails says so in place of its content, and a press has it
  try again, as Schevana's do; one that failed as it opened is opened anew. What
  is caught is a panic: a bad index, a missing value, a call of nothing, a loop
  that has had the processor for two seconds, where Schevana gives a handler a
  tenth of one; a null pointer; and calls that use up the stack. What
  breaks the program's memory still ends it, as does a null pointer in C.
- Two of the backlog's tasks, whose descriptions Schevana reads from its own
  files, say where those are instead, and the base64 of a third is in lines: a
  word of tens of thousands of letters with no break holds up GTK's text, and
  the desktop with it, for a minute or so.

What Aether and aether-ui made hard, and is still open, is in [GAPS.md](GAPS.md).
