# What is left

What the port hasn't yet, or could become. What stands in the way in Aether,
aether-ui and ae3d is in [GAPS.md](GAPS.md), and what differs from Schevana for
good is in [CHECK.md](CHECK.md#what-differs-from-schevana).

## The port

Every part of Schevana that can be is ported, as of `f938a4b`, which was still
the last commit of [its `main`](https://github.com/paveluv/Schevana) on
2026-12-31. What is left to settle:

- [ ] **OpenGL**: whether it is still wanted, now that the paints are drawn by
  Vulkan if nothing is said.
- [ ] **Boids 3D's step as a kernel**: it is a pixel shader that paints the next
  flock, as OpenGL has no kernels. ae3d has them on Vulkan; whether one runs
  beside a view is to be tried.
- [ ] **What is drawn, for a screen reader**: a canvas here has a name, and what is
  drawn on it has none. aether-ui's `canvas_semantics` would tell Linux's screen
  readers and a Mac's of the bars, the menus, the tables and the cards, and let
  them be worked from the keyboard; and the desktop's specs could ask for a thing
  by its name, where now they press at a place.
- [ ] **Windows**: it hasn't been tried. A Mac has, by hand: windows, their edges
  and buttons, and the paints by Metal are as they should be, and the checks have
  yet to run there.
- [ ] **A real screen and GPU, for longer than a try**: the checks have neither.
  How smoothly a window is dragged, and on a screen faster than 60 Hz whether
  Monitor's "Screen" says its rate.
- [ ] **What Schevana does next**: when its `main` moves, the commit in
  [`tools/upstream.sh`](tools/upstream.sh) does, and the translator and the oracle
  say what has changed.

## Schaeme: the Scheme, as a thing of its own

[`schaeme`](lib/schaeme/) is the REPL's Scheme: an interpreter in Aether, on its
standard library alone, with nothing of the desktop's or in C. It isn't
Schevana's, which is Chez. What it is good for elsewhere is a script inside of
another program: the program says how many steps it may take and may stop it,
gives it procedures of its own with a line each, nests environments, and can run
it in an actor.

[Its page](lib/schaeme/README.md) says what it has, and [another](lib/schaeme/R7RS.md)
which of R7RS-small's names. It is ready to be offered to Aether, for its `contrib/`
or as a package for `ae add`:

- [ ] Ask Aether's maintainer where it is wanted, and take it there.
