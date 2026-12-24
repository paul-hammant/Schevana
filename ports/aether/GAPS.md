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

## Open in aether-ui

- Canvas text can't be turned. The titles up the windows' sides are drawn
  from the glyphs' outlines, as `draw_text` does when the drawing is turned.
- Canvas work done in `on_frame` comes before everything GTK does when idle,
  the delivery of `std.worker`'s jobs included. An app whose frames take
  longer than the display's never lays itself out, and its finished jobs pile
  up. `sch_desktop` rests as long as each frame took.
- The pointer's real motion is ignored while the driver is on, so what follows
  it (hover, a drag) can be driven only through the canvas's own routes.
- `window_on_key` on GTK hears a key after the widget that has the keyboard,
  so a text area keeps Ctrl+Tab for itself, and `shortcut` doesn't get it
  either. The driver without `real=1` calls the handler and hides it.

- A canvas has an accessible name but no text or caret to tell of, so a drawn
  field can't be read aloud or edited by a screen reader's keys.
- `canvas_on_hover` is made of `canvas_on_move`, so a canvas that asks for both
  has only the one asked for last, and it takes a pointer that rests for 80 ms
  to have left. `on_hover` on the canvas's widget does neither.

## Open in Aether

Each tried again with 0.1023.0.

- `worker.wait()` can't join once a UI has installed its poster, so a loop
  shared among threads has to count its own shares (`sch_crew`). A
  `worker.shares(n, part)` would spare each program that.
- A slice of pointers can be made (`make([]*P, 0)`), but its type can't be
  written: neither `*P[]` nor `[]*P` is taken for a parameter or a field, so
  those are `ptr[]` and casts.
- A slice of optionals can't be written either (`int?[]`), and
  `make([]int?, 0)` passes the type checker and then fails in the C compiler
  (`unknown type name 'ae_opt_int'`).
- What an untyped `fn` returns through `call` is an int unless the binding
  names its type. The compiler warns of it, and only warns: a pointer cut to
  an int crashes far from the cause.
- `match` takes a name but not an expression in parentheses followed by an
  operator (`match (a % 8) / 3 {`).
