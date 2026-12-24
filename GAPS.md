# What the port ran into, and is still open

For Aether's, aether-ui's and ae3d's maintainers. Each was tried by itself on
2026-12-24, with Aether 0.1026.0 and aether-ui at `6ab7fbe`; what is said of
Aether's `feat/schevana-grove-batch` is of `ba5d4f1`. What has been fixed is
taken out: the history of this file has it.

## Aether: bugs

- **A closure made inside another closure gets the address of a local that the
  outer one sets**, in place of its value. This prints a number that differs
  from run to run, where it should print 7:

  ```aether
  import std.heap
  struct Held { set: fn, later: fn }
  nested(h: *Held) {
      n = 1
      h.set = |v: int| {
          n = v
          h.later = || { println("${n}") }
      }
  }
  main() {
      h = heap.new(Held)
      nested(h)
      f = h.set
      call(f, 7)
      g = h.later
      call(g)
  }
  ```

  The C compiler says so (`assignment to 'int' from 'int *'`), but `ae build`
  succeeds, and a bool is then always true. Two closures side by side share the
  local as they should. A struct on the heap avoids it.
- **Of two modules imported whole that export the same name, the one imported
  first is called**, with no word of it. With `import one (*)` and
  `import two (*)`, swapping the two lines changes what the program does.
- **`int?[]` still fails in the C compiler on the batch branch**, in two ways.
  (In 0.1026.0 it can't be written at all.) This gives `unknown type name
  'ae_opt_int'`; with a function before it that returns an `int?`, it gives
  `incompatible types when assigning to type 'ae_opt_int' from type 'int'`, at
  the `push`.

  ```aether
  f(xs: int?[]) -> int { return xs.len }
  main() {
      xs = make([]int?, 0)
      xs.push(3)
      println("${f(xs)}")
  }
  ```
- **`call(g) as *P`, of an untyped `fn`, cuts the pointer to an int and
  crashes**, with a warning of the C compiler's alone. `let q: *P = call(g)` is
  right. The batch branch refuses the untyped result in other places, not
  under a cast.

## Aether: the guide

- The guide to closures says that they capture by value. Closures share a
  local that one of them sets, which is what a program wants of them.
- **A program can't have a variable for each thread.** A module's `var` is every
  thread's. `std` has thread-locals of its own, but a program that runs one
  interpreter on several threads must call `pthread_getspecific` by `extern`, as
  `sch_lisp` does, which isn't Windows'. A `@thread_local var` would do.

## aether-ui: bugs

- **`focus` on a textarea doesn't let it be typed in (GTK).** The focus goes to
  the scrolled window around the text, and typing goes nowhere until the text is
  clicked. Fixed in `vendor/aether-ui` here, in a commit of its own with a spec
  that fails without it (`textarea_demo`), to be taken upstream.

## aether-ui: missing

- Canvas text can't be turned. The titles up the windows' sides are drawn from
  the glyphs' outlines.
- A canvas has an accessible name but no text or caret to tell of, so a drawn
  field can't be read aloud or edited by a screen reader's keys.
- A canvas can't be asked its size: whoever draws on it keeps what
  `canvas_on_resize` said last.
- A `scrollview` can't be asked or told how far it is scrolled, nor to hide its
  bar, so a page can't have a scroll bar drawn in the style of the rest.
- The pointer's real motion is ignored while the driver is on, so what follows
  it (hover, a drag) can be driven only through the canvas's own routes.

- **`gpuview` hands over a view with depth testing on and a depth buffer that
  nobody has cleared (GTK).** A shader over the whole view then draws nothing,
  with no error. The guide could say so, or the view could begin with it off;
  `sch_gpu` turns it off.

## ae3d

`ae3d.gpu` wrote Rings' six paints out in OpenGL's language the first time, and
what the GPU draws is what the same functions compute here, to one part in 255.

- **It can't be had by itself.** `ae3d.gpu` and `ae3d.shaderlib` need nothing
  else of the engine, and any program with a `gpuview` could use them, but they
  come with a tree of 226 MB. A package of their own, or a place in Aether's
  `contrib`, would do.
- A paint that is translated has to be written in `ae3d.shaderlib`'s words, as a
  quote takes neither a cast (`x as float`) nor `math.sin`. Were those taken, a
  function that is there already could be `@quotable` as it stands.
- **A kernel can't run beside a `gpuview`.** `gpu.kernel` is written out for
  Vulkan only ("OpenGL 4.1 has no compute"), and aether-ui's view is OpenGL 4.1.
  So Boids 3D's paint is on the GPU and its flock isn't. A view that asked for
  OpenGL 4.3, and a kernel written for it, would do on Linux and Windows.
- **A list of ints can't be read on OpenGL.** An `Ints` that a pixel shader
  captures is written as `cells[i]` on a `sampler2D`, which is no GLSL, and no
  error is given. `Floats` are right. `sch_shade` sends an int as two floats.
