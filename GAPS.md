# What the port ran into, and is still open

For Aether's, aether-ui's and ae3d's maintainers. Each was tried by itself on
2026-12-28: Aether's with 0.1040.0, which has none of the bugs that were here
before, and ae3d's at `9e68cd6`. What aether-ui lacks was looked for in its API
at `59d0d0e`. What has been fixed is taken out: the history of this file has it.

## Aether: missing

- **A quote doesn't take a cast.** `x as float` in one is E0800, "can't be
  quoted", and its guide says so: the tree has no node for it. A shader written
  as a quote, and each `@quotable` function it calls, has to say
  `ae3d.shaderlib`'s `float_of(x)`, so a function that is there already often
  can't be quoted as it stands.

## aether-ui: bugs

- **A canvas that is taken away keeps its memory, on GTK**: the surface it is
  painted through, its commands and its input method, 2.4 MB for one of 800 by
  600, for as long as the program runs. A desktop of windows grew by 7 to 10 MB
  with each that was opened and closed. Fixed in `vendor/aether-ui` here, in a
  commit of its own with a spec that fails without it (`canvasgone_demo`), to be
  taken upstream.

## aether-ui: missing

- A canvas has an accessible name but no text or caret to tell of, so a drawn
  field can't be read aloud or edited by a screen reader's keys.
- A canvas can't invert what is under it, or blend with it in any way but
  laying a color over: Schevana's bell flashes by inverting the screen.
- A press that began on one canvas can't be handed on to another that opens
  under the pointer, so a menu can't be chosen from by letting go of the press
  that opened it (Medley's way, Schevana's `menu-choose release`).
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
- **A program that imports `ae3d.quotegen` needs GLFW to link**, though it opens
  no window: the generator of a paint's SPIR-V does, so `tools/paints.sh` does.
- **A paint has to be named to be drawn by Vulkan.** Its SPIR-V is made at the
  program's build, so `sch_vk` finds it by the shader's name, and a paint that
  `tools/paints.ae` doesn't name can't be drawn. OpenGL takes any.
