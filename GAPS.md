# What the port ran into, and is still open

For Aether's, aether-ui's and ae3d's maintainers. Each was tried by itself:
Aether's on 2026-12-29 with 0.1045.0, and ae3d's on 2026-12-28 at `f3a22ae`.
What aether-ui lacks was looked for in its API at `b5fa34b`. What has been fixed
is taken out: the history of this file has it.

## Aether: missing

- **A read through a null pointer is no panic**, so `try` doesn't see it: it ends
  the program by SIGSEGV. A window here that does so takes the desktop with it.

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

- **`ae add` takes a tag, and not a commit.** `ae add
  github.com/aether-lang-dev/aether-ui@d5fc06929d601e62e9327ce7ceaf5b5f9b1b69fd`
  asks the forge for a tag of that name, and is told 404. aether-ui, ae2d and
  ae3d have no tags, so `tools/deps.sh` fetches them with git.

- **A dependency's own `[patch]` holds for whoever depends on it.** aether-ui's
  and ae3d's say that ae2d is in `deps/ae2d`, their submodule, which a forge's
  archive leaves empty. A project that names ae2d as well is refused: it
  "resolves to two places". (Tried with a mirror that gave them tags.)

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
