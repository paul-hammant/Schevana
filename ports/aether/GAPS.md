# What the port ran into

For Aether's and aether-ui's maintainers, as seen at the commits in
[vendor/README.md](../../vendor/README.md).

## Closed here, in `vendor/aether-ui`

- A `zstack`'s child couldn't come to the front, which a window manager
  needs. `zstack_raise(stack, child)`, in all five back ends, with a demo and
  a spec.
- A canvas that takes text took the keyboard as soon as it was on screen, so
  of several drawn fields the last had it. `canvas_waits_for_focus(cid)`.
- On GTK 4, a text field couldn't be lower than the theme's 34 pixels.
- On GTK 4, the colors set on a text area or a picker stopped at its outer
  widget and left white boxes on a dark window.

## aether-ui: bugs

- `canvas_on_hover` is made of `canvas_on_move`, so a canvas that asks for both
  has only the one asked for last, and it takes a pointer that rests for 80 ms
  to have left. `on_hover` on the canvas's widget does neither.
- Canvas work done in `on_frame` comes before everything GTK does when idle,
  the delivery of `std.worker`'s jobs included. An app whose frames take
  longer than the display's never lays itself out, and its finished jobs pile
  up. `sch_desktop` rests as long as each frame took.
- `window_on_key` on GTK hears a key after the widget that has the keyboard,
  so a text area keeps Ctrl+Tab for itself, and `shortcut` doesn't get it
  either. The driver without `real=1` calls the handler and hides it.

## aether-ui: missing

- Canvas text can't be turned. The titles up the windows' sides are drawn
  from the glyphs' outlines, as `draw_text` does when the drawing is turned.
- A canvas has an accessible name but no text or caret to tell of, so a drawn
  field can't be read aloud or edited by a screen reader's keys.
- A canvas can't be asked its size: whoever draws on it keeps what
  `canvas_on_resize` said last.
- A `scrollview` can't be asked or told how far it is scrolled, nor to hide
  its bar, so a page can't have a scroll bar drawn in the style of the rest.
- The pointer's real motion is ignored while the driver is on, so what follows
  it (hover, a drag) can be driven only through the canvas's own routes.

## Aether: bugs

Each tried by itself with 0.1023.0.

- A closure made inside another closure gets the address of a local that the
  outer one sets, in place of its value. This prints a number that differs
  from run to run, where it should print 7:

  ```aether
  nested(h: *Held) {
      n = 1
      h.set = |v: int| {
          n = v
          h.later = || { println("${n}") }
      }
  }
  ```

  The C compiler says so (`assignment to 'int' from 'int *'`), but `ae build`
  succeeds, and a bool is then always true. Two closures side by side share
  the local as they should. A struct on the heap avoids it.
- Of two modules imported whole (`import one (*)`) that export the same name,
  the one imported first is called, with no word of it. Swapping the two
  imports changes what the program does.
- `make([]int?, 0)` passes the type checker and then fails in the C compiler
  (`'ae_opt_int' undeclared`).
- What an untyped `fn` returns through `call` is an int unless the binding
  names its type. The compiler warns of it, and only warns: a pointer cut to
  an int crashes far from the cause.

## Aether: missing

- `worker.wait()` can't join once a UI has installed its poster, so a loop
  shared among threads has to count its own shares (`sch_crew`). A
  `worker.shares(n, part)` would spare each program that.
- A slice of pointers can be made (`make([]*P, 0)`), but its type can't be
  written: neither `*P[]` nor `[]*P` is taken for a parameter or a field, so
  those are `ptr[]` and casts. Nor can a slice of optionals' (`int?[]`).
- `match` takes a name but not an expression in parentheses followed by an
  operator (`match (a % 8) / 3 {`).
- The guide to closures says that they capture by value. Closures share a
  local that one of them sets, which is what a program wants of them.

## ae3d

Nothing is known yet, as nothing here uses it. Boids 3D projects its own
points onto a canvas, as Schevana's does. The GPU's shaders are where the port
would first try it.
