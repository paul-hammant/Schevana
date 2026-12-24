# What the port ran into, and is still open

For Aether's, aether-ui's and ae3d's maintainers. Each was tried by itself on
2026-12-24, with Aether 0.1025.0, with its `feat/schevana-grove-batch` at
`ba5d4f1`, and with aether-ui at `94a0ad0`. What has been fixed is taken out:
the history of this file has it.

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
  (In 0.1025.0 it can't be written at all.) This gives `unknown type name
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

## aether-ui: bugs

- **Finished jobs starve behind frames (GTK).** What `on_frame` draws comes
  before everything GTK does when idle, the delivery of `background`'s results
  included. With 25 ms of work in each frame, none of 20 jobs was delivered in
  3 seconds; with 2 ms, all were. `sch_desktop` rests as long as each frame
  took.
- **A text area keeps Ctrl+Tab for itself (GTK)**: with the keyboard in one,
  neither `shortcut("Ctrl+Tab")` nor `window_on_key` hears it. The driver
  without `real=1` calls the handler and hides it.
- **`canvas_on_hover` takes the place of `canvas_on_move`**, of which it is
  made, so a canvas that asks for both has only the one asked for last; and a
  pointer that rests for 80 ms is said to have left. `on_hover` on the canvas's
  widget does neither.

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

## ae3d

Nothing is known yet, as nothing here uses it. The GPU's shaders are where the
port will first try it.
