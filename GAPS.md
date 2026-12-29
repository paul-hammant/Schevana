# What the port ran into, and is still open

For Aether's, aether-ui's and ae3d's maintainers. Each was tried by itself on
2026-12-28: Aether's with 0.1040.0, and ae3d's at `9e68cd6`. What aether-ui lacks was looked for in its API
at `d5fc069`. What has been fixed is taken out: the history of this file has it.

## Aether: bugs

- **A panic that is caught may crash the program**, where a function that has
  returned had a statement such as `x = wide(ink("a"))`, and `ink` returns a
  struct that owns a string. The statement destroys its temporary and leaves it
  in the unwind journal while a `try` is live, so the panic destroys it again.
  This prints 1, and should print 0. Fixed in `vendor/aether` here, in a commit
  of its own with a test that fails without it, to be taken upstream.

  ```aether
  import std.string
  extern aether_unwind_journal_size() -> int
  struct Ink { r: float, key: string }
  ink(key: string) -> Ink { return Ink { r: 0.5, key: string.concat(key, "!") } }
  wide(i: Ink) -> float { return i.r }
  widens(on: bool) { if on { _x = wide(ink("a")) } }
  main() {
      try {
          was = aether_unwind_journal_size()
          widens(true)
          println("${aether_unwind_journal_size() - was}")
      } catch why { println(why) }
  }
  ```

## Aether: missing

- **A read through a null pointer is no panic**, so `try` doesn't see it: it ends
  the program by SIGSEGV. A window here that does so takes the desktop with it.

- **A quote doesn't take a cast.** `x as float` in one is E0800, "can't be
  quoted", and its guide says so: the tree has no node for it. A shader written
  as a quote, and each `@quotable` function it calls, has to say
  `ae3d.shaderlib`'s `float_of(x)`, so a function that is there already often
  can't be quoted as it stands.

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
- **A program that imports `ae3d.quotegen` needs GLFW to link**, though it opens
  no window: the generator of a paint's SPIR-V does, so `tools/paints.sh` does.
- **A paint has to be named to be drawn by Vulkan.** Its SPIR-V is made at the
  program's build, so `sch_vk` finds it by the shader's name, and a paint that
  `tools/paints.ae` doesn't name can't be drawn. OpenGL takes any.
