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
- [ ] **macOS and Windows**: neither has been tried.
- [ ] **A real screen and GPU, for longer than a try**: the checks have neither.
  How smoothly a window is dragged, and on a screen faster than 60 Hz whether
  Monitor's "Screen" says its rate.
- [ ] **A newer aether-ui**, at `fec168bc` or later. AeVG has gone from it to
  ae2d, so the two move in one commit of [`tools/deps.sh`](tools/deps.sh).
- [ ] **What follows Aether 0.1053.0**: a deadline that a program can give its own
  code would do away with [`tools/loops.sh`](tools/loops.sh), and a null read that
  is a panic by a build flag with half of [`fault.c`](lib/sch_guard/fault.c).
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
