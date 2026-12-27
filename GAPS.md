# What the port ran into, and is still open

For Aether's, aether-ui's and ae3d's maintainers. Each was tried by itself.
All were tried again on 2026-12-27: Aether's with 0.1035.0, whose compiler is
0.1036.0's too, aether-ui's bug at `79d1cde`, and ae3d's at `215d863`. What
aether-ui lacks was looked for in its API at `79d1cde`. What has been fixed is
taken out: the history of this file has it.

## Aether: bugs

- **`b = r!.box()` calls the file's own `box`, not the method of what `r`
  holds.** 0.1035.0 has the receiver's type decide, but not where an optional is
  unwrapped and the result is given to a variable. This stops with "'box'
  returns no value, so there is nothing to assign here"; in a module it is the
  same. `return r!.box()` is right, and so is `s = r!` with `b = s.box()` after
  it. Styles have a `box` of their own, so the translator writes
  `region_box(r)`.

  ```aether
  // lib/regions/module.ae
  exports (Region, box, found)
  struct Region { x: int }
  box(r: Region) -> int { return r.x }
  found(x: int) -> Region? {
      if x > 0 { return Region { x: x } }
      return none
  }
  // main.ae
  import regions (Region, found)
  box(x: int, y: int) { println("${x} ${y}") }
  main() {
      r = found(7)
      b = r!.box()
      println("${b}")
  }
  ```

## aether-ui: bugs

- **The driver's `/widgets` is no JSON once a long text is cut inside a
  character.** A widget's text is copied into 1023 bytes, and half a UTF-8
  character went out as it was, so every lookup of a spec's found nothing from
  then on. Fixed in `vendor/aether-ui` here, in a commit of its own with a spec
  that fails without it (`textarea_demo`), to be taken upstream.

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
- A paint that is translated has to be written in `ae3d.shaderlib`'s words, as a
  quote doesn't take a cast (`x as float`). Were it taken, more functions that
  are there already could be `@quotable` as they stand.
- **A kernel can't run beside a `gpuview`.** `gpu.kernel` is written out for
  Vulkan only ("OpenGL 4.1 has no compute"), and aether-ui's view is OpenGL 4.1.
  So Boids 3D's step is a pixel shader that paints the next flock into a
  picture of floats, which is read back (`sch_gpu.pass_run`), and its two other
  compute shaders are a crew of threads'. A view that asked for OpenGL 4.3, and
  a kernel written for it, would do on Linux and Windows.
- **A list of ints can't be read on OpenGL.** An `Ints` that a pixel shader
  captures is written as `cells[i]` on a `sampler2D`, which is no GLSL, and no
  error is given. `Floats` are right. `sch_shade` sends an int as two floats.
