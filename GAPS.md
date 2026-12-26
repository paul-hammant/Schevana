# What the port ran into, and is still open

For Aether's, aether-ui's and ae3d's maintainers. Each was tried by itself.
Aether's were tried again on 2026-12-26 with 0.1034.0, and all still stand.
aether-ui's were looked for in its changelog at `eb17c47`, where none is said
to be done; ae3d's are as they were at `1044cb5`. What has been fixed is taken
out: the history of this file has it.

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
- **`int?[]` still fails in the C compiler**, in two ways. This gives `unknown type name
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
  right. The untyped result is refused in other places, not under a cast. As a
  branch of an `if` it is cut too: `let q: ptr = if one { call(f) } else {
  call(g) }` compiles, and `q` is no pointer.
- **A `for` variable that is bound again with another type fails in the C
  compiler.** After `for n in those { ... }` over a `ptr[]`, `n = those[0] as *P`
  and `n.a` give `request for member 'a' in something not a structure or union`.
  With the two the other way round Aether's own checker says what is wrong.

- **A module's function called `push` takes the place of every slice's
  `.push(...)` in that module.** With `lib/stacks/module.ae` as below, a
  program that imports it stops with "Argument 1 's' of 'stacks_push': expected
  *stacks.Stack, got array" at `s.xs.push(1)`. In one file with no module the
  same two lines are fine. So `sch_lisp`'s is called `frame`. It is so for any
  method: where a translated style has a `box` of its own, a region's `.box()`
  found that one, so the translator writes `region_box(r)`.

  ```aether
  exports (Stack, grow)
  struct Stack { top: int, xs: int[] }
  push(s: *Stack, n: int) { s.top = s.top + n }
  grow(s: *Stack) {
      s.xs.push(1)
      push(s, 2)
  }
  ```

- **A struct that a module keeps to itself clashes with another module's
  of the same name.** `one` exports its `Frame` and is imported with `(*)`;
  `two` has a `Frame` that it doesn't export, and is imported by its name
  alone. `Frame { w: 2 }` in the importing file then stops with "struct
  'Frame' is ambiguous here: the imported modules 'one' and 'two' each define
  one", though `two`'s can't be named from there. So `sch_lisp`'s is called
  `Pending`.

  ```aether
  // lib/one/module.ae
  exports (Frame)
  struct Frame { w: int }
  // lib/two/module.ae
  exports (count)
  struct Frame { n: int }
  count() -> int { return Frame { n: 3 }.n }
  // main.ae
  import one (*)
  import two
  main() { println("${Frame { w: 2 }.w} ${two.count()}") }
  ```

- **A socket that has read the end of what its peer sent can't answer it.**
  A peer that sends a request and stops writing, to wait for the answer
  (`printf 'ping' | nc -UN path`), is read to its end by `tcp.read`; the
  `tcp.write` after that gives "send failed", though only the peer's half is
  closed, and the peer gets nothing. This prints "read 'ping', then sent 0:
  send failed". So the Debug REPL takes a socket that is readable with nothing
  `tcp.available` as its request's end, and never reads that far. There is no
  `shutdown` either, for a client to stop writing by.

  ```aether
  import std.tcp
  main() {
      server, _why = tcp.listen_unix("/tmp/half.sock")
      sock, _bad = tcp.accept(server)
      text = ""
      while true {
          data, ended = tcp.read(sock, 4096)
          if ended != "" { break }
          text = "${text}${data}"
      }
      sent, err = tcp.write(sock, "pong\n")
      println("read '${text}', then sent ${sent}: ${err}")
  }
  ```

## Aether: the build

- **The build cache misses a change to a file that an `@source` file
  includes.** With `lib/withc/module.ae` naming `@source("answer.c")`, and
  `answer.c` beginning `#include "inner.c"`, a change to `inner.c` builds the
  old program again; `ae cache clear` brings the new one. A change to
  `answer.c` itself is seen. aether-ui's backends include their driver so.

## Aether: the guide

- The guide to closures says that they capture by value. Closures share a
  local that one of them sets, which is what a program wants of them.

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
  quote takes neither a cast (`x as float`) nor `math.sin`. Were those taken, a
  function that is there already could be `@quotable` as it stands.
- **A kernel can't run beside a `gpuview`.** `gpu.kernel` is written out for
  Vulkan only ("OpenGL 4.1 has no compute"), and aether-ui's view is OpenGL 4.1.
  So Boids 3D's step is a pixel shader that paints the next flock into a
  picture of floats, which is read back (`sch_gpu.pass_run`), and its two other
  compute shaders are a crew of threads'. A view that asked for OpenGL 4.3, and
  a kernel written for it, would do on Linux and Windows.
- **A kernel's helper can't be handed a buffer.** `twice(b: Floats, i: int)`
  called from a `gpu.kernel` quote that captures `b` is refused: "twice's b is
  a Floats, which GLSL has no type for". A pixel shader has
  `gpu.read_in_place` for it; a kernel has nothing, and Schevana's shaders read
  their buffers through such helpers.
- **A list of ints can't be read on OpenGL.** An `Ints` that a pixel shader
  captures is written as `cells[i]` on a `sampler2D`, which is no GLSL, and no
  error is given. `Floats` are right. `sch_shade` sends an int as two floats.
