# What the port ran into, and is still open

For Aether's, aether-ui's and ae3d's maintainers. Each was tried by itself, and
again on 2026-12-27: Aether's with 0.1038.0, which fixes every bug of its own
that was here, aether-ui's bug at `79d1cde`, and ae3d's at `215d863`. What
aether-ui lacks was looked for in its API at `79d1cde`. What has been fixed is
taken out: the history of this file has it.

## Aether: missing

- **A quote doesn't take a cast.** `x as float` in one is E0800, "can't be
  quoted", and its guide says so: the tree has no node for it. A shader written
  as a quote, and each `@quotable` function it calls, has to say
  `ae3d.shaderlib`'s `float_of(x)`, so a function that is there already often
  can't be quoted as it stands.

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
- **A kernel can't run beside a `gpuview`.** `gpu.kernel` is written out for
  Vulkan only ("OpenGL 4.1 has no compute"), and aether-ui's view is OpenGL 4.1.
  So Boids 3D's step is a pixel shader that paints the next flock into a
  picture of floats, which is read back (`sch_gpu.pass_run`), and its two other
  compute shaders are a crew of threads'. A view that asked for OpenGL 4.3, and
  a kernel written for it, would do on Linux and Windows.
- **A list of ints can't be read on OpenGL.** An `Ints` that a pixel shader
  captures is written as `cells[i]` on a `sampler2D`, which is no GLSL, and no
  error is given. `Floats` are right. `sch_shade` sends an int as two floats.
