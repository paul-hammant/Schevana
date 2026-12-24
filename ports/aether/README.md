# Schevana in Aether

Schevana's desktop and its apps on [aether-ui](../../vendor/aether-ui): the
windows with their titles turned up the left side, or in any other of its
seventeen styles; the bars, the launcher, and seventeen apps.

```aether
desktop("Schevana", 1200, 800) {
    app("Life", 720, 466) callback |p: *Pane| {
        content(p) {
            surface() callback |w: float, h: float| { ... }
            each_frame() callback { ... }
            on_keys() callback |k: string| { ... }
        }
    }
    starts("Life", -1, -1)
}
```

## Running

Aether first, into `/usr/local` or a prefix of yours; aether-ui's README says
what it needs of the system (on Linux, GTK 4):

```bash
make -C vendor/aether -j4 install PREFIX=/usr/local
```

```bash
mkdir -p ports/aether/build
```

```bash
ae build ports/aether/schevana.ae --lib ports/aether/lib \
  --lib vendor/aether-ui -o ports/aether/build/schevana
```

```bash
ports/aether/build/schevana
```

It begins in the look it had last, which it keeps in `~/.schevana-in-aether`;
`SCHEVANA_LOOK` names another file, or `none`.

With names after it, it opens those apps: `schevana Life "Boids 3D"`. With
`--style mac` before them it begins in another style than Spine; Settings and
the REPL's `(set-style! 'genera)` change it at any time.

## How it is made

**Scheme translates Scheme.** `tools/aether.ss` reads Schevana's libraries as
data, works out the types from how values are used, and writes Aether: a
record becomes a struct, a named let a `while`, an inner procedure a function
given what it captured, a shader a function of a pixel. It does the parts
where a slip would be hard to see: puzzles, simulations, paints, compute
shaders, icons, palettes, the styles' window frames, bars, controls, menus,
toasts, boards, fields, tables and dialogs, the backlog. `tools/aether/ports.ss` says what each port takes. The files it writes say so at the top; don't edit them, run

```bash
scheme --script tools/aether.ss --all
```

**The rest is written by hand**, in the style of Aether's
`docs/closures-and-builder-dsl.md`:

| Library | What it is | Useful elsewhere |
|---|---|---|
| `sch_desktop` | the desktop as a builder: apps, panes, bars, launcher | yes |
| `sch_wm` | the window manager alone: stacking, snapping, focus; no UI | yes |
| `sch_style` | the style in use: seventeen ways to draw a frame and its bars | yes |
| `sch_menu`, `sch_toasts` | a menu and notices as data | yes |
| `sch_menus` | both, drawn as the style in use draws them | |
| `sch_frame`, `sch_bars` | what the translated styles are written on | |
| `sch_bitmap` | the CADR's, Genera's, Medley's and OLGX's bitmap fonts | yes |
| `sch_kit` | aether-ui's widgets in the theme's colors | yes |
| `sch_draw` | shapes, inks and text, turned text too, and a recorder that turns drawing into lines a test can read | yes |
| `sch_theme`, `sch_palettes` | eighteen palettes and the colors derived from them | yes |
| `sch_complete` | the matcher that ranks `swt` as `set-window-title!` | yes |
| `sch_lisp` | a small Scheme with proper tail calls, for the REPLs | yes |
| `sch_crew` | a loop shared out among threads | yes |
| `sch_tasks` | a task board, and boards written as blocks | yes |
| `sch_lanes` | where a board's cards lie and a dragged one lands; no UI | yes |
| `sch_boards`, `sch_cards`, `sch_task_board` | the board's parts in the style in use, a task's card, and both as a widget | |
| `sch_table` | a table or a tree on a canvas: sorting, branches, a scroll bar | yes |
| `sch_scrollbar` | what a press and a drag of a scroll bar scroll to | yes |
| `sch_tables`, `sch_task_cells` | their parts in the style in use, and Tasks' cells | |
| `sch_edit` | editing a text: caret, selection, words, rows, undo; no UI | yes |
| `sch_write` | a text to type in: the toolkit's, or `sch_textbox`, a drawn one with any font | yes |
| `sch_dialog`, `sch_month` | a question over a window, a calendar, and the month it shows | yes |
| `sch_popups` | dialogs, calendars, tooltips, banners and radio buttons in the style in use | |
| `sch_profile` | whose time each tick was, and which came late: what Monitor tells | yes |
| `sch_charts` | stacked bars, lines, a sparkline and a legend, in the style's colors or patterns | |
| `sch_label` | text to read, the toolkit's or drawn in a style's bitmap font | |
| `sch_options` | what can be changed of each style, written from Schevana's own lists | |
| `sch_hues`, `sch_preview` | a color's hue, saturation and lightness; a style in small | |
| `sch_saved` | the look, kept from one run to the next with `std.recoverable` | |
| `sch_text` | text wrapped in rows as Schevana's editor wraps it | yes |
| `app_*` | an app each | |

## Tests

```bash
ports/aether/tests/run.sh
```

- **translator**: the written files are what the translator writes now.
- **oracle**: `oracle.ss` runs Schevana's own libraries in Chez and prints
  what they compute and draw; `trace.ae` does the same with the ports;
  `compare.ss` holds the lists to each other, line by line. About 68,000
  lines, over twenty-three scenarios.
- **unit**: the window manager, the board, the Lisp, the crew, the clock, the
  notices, a board's lanes, scroll bars, undo,
  a month, the look's file, the profiler,
  environments.
- **desktop**: the real program, driven by presses, drags and keys: two
  specs, each with a desktop of its own, side by side.

The oracle doesn't cover Springies' and Boids' own random kicks (Schevana
draws them in an order Scheme leaves open), the icons, the pixels that reach
the screen, or the apps' own code around the ports, which was looked at.

Only Linux with GTK 4 has been run. The changes to aether-ui's Windows back
end were compiled, not run; those to the Mac's, iOS's and Android's were not
even compiled.

## What differs from Schevana

- The styles draw the windows' frames, the bars, the wallpaper, the menus,
  the toasts, the Tasks board, tables and trees, and the buttons, sliders,
  switches, tabs, drop-downs, fields, progress bars, radio buttons, banners,
  tooltips, dialogs and calendars, and set the palette
  and the text's size. Where a style has bitmap fonts (Genera, the CADR,
  Interlisp), the text in a field and in the REPL is drawn in them; a screen
  reader hears such a text's name and not what is in it, so the other styles
  keep the toolkit's; labels are drawn in them too, where their name is all
  they say. A page that scrolls has the toolkit's scroll bar.
  Medley's outside scroll bar stands inside, and a window can't be shaded up
  to its title.
- GNOME's launcher is the desktop's list of apps, not its grid.
- The REPL runs `sch_lisp`, not Chez: enough to open, move and paint windows
  and to define things, with no macros, libraries or live redefinition of the
  system. Its environments are of Schevana's kinds: a sandbox, a private and a
  pure namespace have Scheme and what is shared with them, and none changes
  what it was given. They have no threads of their own yet, a name is shared
  under itself, and the Debug REPL keeps names only.
- Paints and compute shaders run on the CPU, on four threads, at half the
  size. Boids 3D takes up to 2000 birds, not 4096.
- Settings has no typefaces to choose, no Overrides that hold in every style,
  no saving a style as a new one, and no Display or Paths tab. Of the
  behaviors it has the two that the port knows.
- Monitor tells a window's time by its events, timers, frames and drawing.
  What a control in it does, the toolkit's own work and the wait are one band,
  as nothing here can tell them apart. Late is past one and a half sixtieths
  of a second on any screen. It has no processes to list yet.
- Pipeline shows the drawing's records; there is no GPU tape to show.
- Four of the backlog's tasks, whose descriptions Schevana reads from files,
  are left out.

What Aether and aether-ui made hard is in [GAPS.md](GAPS.md).
