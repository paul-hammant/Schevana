# What the port ran into, and is still open

For Aether's, aether-ui's and ae3d's maintainers. Each was tried by itself:
Aether's on 2026-12-31 with 0.1053.0, and ae3d's on 2026-12-28 at `f3a22ae`.
What aether-ui lacks was looked for in its API at `56928c9`. What has been fixed
is taken out: the history of this file has it.

## Aether: missing

- **A read through a null pointer is a panic only if whoever starts the program
  asks for it**, by `AETHER_CATCH_SIGNALS=1` in the environment: the program can't
  say so itself. Without it, it ends by SIGSEGV. `sch_guard` has a handler of its
  own ([fault.c](lib/sch_guard/fault.c)), for the program's own code on Linux on
  x86-64.

- **`--stack-check` leaves a closure's body out**, as its guide says: one that
  calls itself without end still ends the program. What a window does is nearly
  all closures, so `sch_guard` keeps GCC's `-fsplit-stack`, for which it has a
  `__morestack` that panics.

- **A quote doesn't take a cast.** `x as float` in one is E0800, "can't be
  quoted", and its guide says so: the tree has no node for it. A shader written
  as a quote, and each `@quotable` function it calls, has to say
  `ae3d.shaderlib`'s `float_of(x)`, so a function that is there already often
  can't be quoted as it stands.

- **A program can't give its own code a deadline.** A library's loops look
  whether their call has had its time, and end it by a panic if so
  (docs/emit-lib.md); a program's don't. `aetherc --preempt` has each loop call
  `sched_yield` every 10,000 times around, but `ae build` can't be told to.
  So `tools/loops.sh` puts a compiler in between that is, and `sch_guard` has
  that call come to it (`-Dsched_yield=`). It counts in one variable for all
  threads, which costs a paint on four of them a fifth of its time.

## aether-ui: missing

- A canvas has an accessible name but no text or caret to tell of, so a drawn
  field can't be read aloud or edited by a screen reader's keys.
- A widget's colors can't be turned to their opposites, but by GTK's own style
  rule (`filter: invert(1)`), which `ring_bell` gives it: `canvas_invert_rect` is
  for what the canvas itself has drawn. Elsewhere the bell is a veil.
- A `gpuview` has no way to make its OpenGL the one in use, for an app to delete
  what it made there before the widget goes. `sch_gl` reads a pixel, which does
  so on the way.
- An app can't be drawn bigger or smaller than the desktop's own scale, as
  Schevana's Settings lets one choose from 100% to 300%.

## ae3d

`ae3d.gpu` wrote Rings' six paints out in OpenGL's language the first time, and
what the GPU draws is what the same functions compute here, to one part in 255.

- **It can't be had by itself.** `ae3d.gpu` and `ae3d.shaderlib` need nothing
  else of the engine, and any program with a `gpuview` could use them, but they
  come with a tree of 226 MB. A package of their own, or a place in Aether's
  `contrib`, would do.
- **A kernel can't run beside a `gpuview`.** `gpu.kernel` is written out for
  Vulkan only ("OpenGL 4.1 has no compute"), and aether-ui's view is OpenGL 4.1.
  So Boids 3D's step is a pixel shader that paints the next flock into a
  picture of floats, which is read back (`glpass.pass_run`). A view that asked
  for OpenGL 4.3, and a kernel written for it, would do on Linux and Windows.
- **A list of ints can't be read on OpenGL**, and is refused with an error that
  says so. A texture of ints (`isampler2D`) would hold one. `sch_shade` sends an
  int as two floats.
- **A paint has to be named to be drawn by Vulkan.** Its SPIR-V is made at the
  program's build, so `sch_panel` finds it by the shader's name, and a paint that
  `tools/paints.ae` doesn't name can't be drawn. OpenGL takes any.
