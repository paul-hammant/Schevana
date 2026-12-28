# What the port ran into, and is still open

For Aether's, aether-ui's and ae3d's maintainers. Each was tried by itself:
Aether's on 2026-12-27 with 0.1039.0, and ae3d's on 2026-12-28 at `bd4d3e6`.
What aether-ui lacks was looked for in its API at `5575413`. What has been fixed
is taken out: the history of this file has it.

## Aether: bugs

- **A slice that `_p` owns fails in the C compiler**: "'_p' redeclared as
  different kind of symbol". `_p` is the name of a pointer in the function that
  is written out to free the slice (`_ae_defer_1`), as `_e` and `_env` were in a
  closure's before 0.1035.0. `_q` is fine.

  ```aether
  made(n: int) -> int[] {
      a = make([]int, n)
      return a
  }
  main() {
      _p = made(3)
      println("ok")
  }
  ```

## Aether: missing

- **A quote doesn't take a cast.** `x as float` in one is E0800, "can't be
  quoted", and its guide says so: the tree has no node for it. A shader written
  as a quote, and each `@quotable` function it calls, has to say
  `ae3d.shaderlib`'s `float_of(x)`, so a function that is there already often
  can't be quoted as it stands.

## aether-ui: missing

- A canvas has an accessible name but no text or caret to tell of, so a drawn
  field can't be read aloud or edited by a screen reader's keys.
- A canvas can't invert what is under it, or blend with it in any way but
  laying a color over: Schevana's bell flashes by inverting the screen.
- A press that began on one canvas can't be handed on to another that opens
  under the pointer, so a menu can't be chosen from by letting go of the press
  that opened it (Medley's way, Schevana's `menu-choose release`).
- An app can't save a picture of its own window: every backend makes one for
  the driver's `/screenshot`, and no call hands it to the app. Schevana's F12
  saves the screen as a PNG.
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
- **After `glpass.pass_lost` a list is read again from where it was**, though
  `pass_set_floats` says that its memory may be freed once it is drawn. The
  lists here are kept as long as their passes. A fix is being written there.
