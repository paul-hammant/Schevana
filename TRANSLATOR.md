# How Schevana is translated

[`tools/aether.ss`](tools/aether.ss) reads Schevana's libraries as data, as
Scheme's `read` gives them, and says them again in Aether:

- a record becomes a struct, and a list or a vector a slice;
- a named `let` that only goes round becomes a `while`, and a `map` a loop;
- a procedure inside another becomes a function of its own, given what it used
  of the other;
- a shader becomes a function of a pixel, or of a cell; and where its port says
  `quotable`, one that a quote can hold, so that the GPU runs that same function;
- a compute shader of a port that says `slots` becomes a function of one number
  that it would write, so that a pixel shader can run it;
- a style's settings, a palette, a font and the demo's tasks become data.

The types come from how the program uses its values: each variable starts as
nothing known, and takes the join of all that reaches it, until nothing changes.
Whatever a procedure reaches is translated with it. A form that it can't say
stops it, with the procedure's name.

[`tools/aether/ports.ss`](tools/aether/ports.ss) says what each port takes: its
files, the procedures to start from with the types they are given, and the names
that a module written by hand provides.

A file that it wrote says so at its top. Don't edit one: change the translator,
or what it takes, and run

```bash
scheme --script tools/aether.ss --all
```

It needs Chez Scheme 10, and nothing else: Schevana's own tree comes by itself
([CHECK.md](CHECK.md#schevanas-own-tree)).

## Adding a port, step by step

1. Find the procedures worth having in Schevana's tree, `upstream/`: those that
   compute or draw, not those that open a window.
2. Describe the port in `tools/aether/ports.ss`. This one takes one procedure of
   Boids', which says what goes under its window:

   ```scheme
   (port! 'trial
     '(from "demo/boids.sls")
     '(says "A trial: what Boids says under its window.")
     '(strip "boids-")
     '(imports sch_core)
     '(roots (boids-status-text int float bool)))
   ```

   `strip` is what its names lose, and `roots` has the type of each argument.
   If it belongs to an app, add it to `homes!`, near the top, and it is written
   beside the app rather than in `lib/`.
3. Write it:

   ```bash
   scheme --script tools/aether.ss trial
   ```

   A program that has `import trial`, built with `--lib lib`, can call
   `trial.status_text(150, 0.1, true)`.
4. If it stops at `no way to say`, the name after that is one that Aether has
   under another name, or that a module written by hand should provide: say so
   with `extern`. If a type is wrong, `types` gives a variable's. The top of
   `ports.ss` lists every clause.
5. Add a scenario of the same name to `tests/oracle.ss`, which runs Schevana's,
   and to `tests/trace.ae`, which runs the port; add the name to `scenarios` in
   `tests/run.sh`; and run

   ```bash
   tests/run.sh translator oracle
   ```

   The first line that differs says where to look.
6. Only then write the window around it.

## What is written by hand

In the style of Aether's
[closures and builder DSL](https://github.com/aether-lang-dev/aether/blob/v0.1045.0/docs/closures-and-builder-dsl.md). The
last column says what could serve a program that has nothing to do with Schevana.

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
| `sch_complete` | the matcher that ranks `swt` as `set-window-title!`, and what is completed by where the caret is | yes |
| [`schaeme`](lib/schaeme/) | a Scheme to put into a program, on the standard library alone: the REPLs' | yes |
| `sch_stalls` | aether-ui's stall journal, read for Monitor | yes |
| `sch_wire` | the datum that the Debug REPL answers a program outside with | yes |
| `sch_syntax` | the colors of a line of Scheme, for the REPLs | yes |
| `sch_guard`, `sch_ears` | running a window's code so that a failure in it is that window's, and the toolkit's callbacks by the same names, run so | by `sch_guard` alone |
| `sch_picture` | the first free name for a picture of the screen | yes |
| `sch_steps` | a segmented control's joins and a stepper's typing | yes |
| `sch_checklist` | the checklist of Schevana's window-demo, as data | yes |
| `sch_gpu`, `sch_gl`, `sch_panel`, `sch_shade` | a shader over a box of a window, drawn by the GPU with OpenGL or Vulkan, and the words and lists a paint needs besides ae3d's | yes |
| `sch_paint` | a window drawn over a paint, on the GPU or, with `--gpu off`, here | yes |
| `sch_proc` | processes: forms that run a turn at a time, each a machine of `schaeme`'s | yes |
| `sch_envs` | what a form says of environments and their threads: `env-fork`, `vat-send!`, `proc-wait` | yes |
| `sch_vat` | an environment whose forms an actor of its own evaluates, a slice for each message, and its jobs | yes |
| `sch_grid`, `sch_grid_view` | GNOME's app grid: its keys and pages, and showing it | yes |
| `sch_page` | a page that scrolls, by the bar that the style draws | yes |
| `sch_crew` | a loop shared out among threads | yes |
| `sch_grips` | the edges and corners by which a window is resized, as its style leaves them | yes |
| `sch_parts`, `sch_keys` | a picture said by its parts, and what an app's keys do; no UI | yes |
| `sch_things`, `sch_commands` | the things that printed text stands for, as Genera's presentations; and what can be done with them | the first |
| `sch_said` | what is drawn, in words for a screen reader, the keyboard and the specs; no UI | yes |
| `sch_tabs`, `sch_listing`, `sch_box` | an app's tabs, a table said by its columns, and a drawing among widgets | the first, and a listing's widths |
| `sch_side`, `sch_strip` | a toy's window of rules or controls, and the strip under its picture, with the button for it | |
| `sch_tasks` | a task board, and boards written as blocks | yes |
| `sch_lanes` | where a board's cards lie and a dragged one lands; no UI | yes |
| `sch_boards`, `sch_cards`, `sch_task_board` | the board's parts in the style in use, a task's card, and both as a widget | |
| `sch_table` | a table or a tree on a canvas: sorting, branches, a scroll bar | yes |
| `sch_scrollbar` | what a press and a drag of a scroll bar scroll to | yes |
| `sch_tables`, `sch_task_cells` | their parts in the style in use, and Tasks' cells | |
| `sch_edit` | editing a text: caret, selection, words, rows, undo; no UI | yes |
| `sch_write` | a text to type in: the toolkit's, or `sch_textbox`, a drawn one with any font | yes |
| `sch_file_dialog` | the window that picks a file or a folder, on `sch_files` | |
| `sch_long_text` | two texts as long as a task's may be, for the backlog | by `spec_tasks` |
| `sch_viewer`, `sch_shot` | a picture that is zoomed and moved, and the window's pixels to look into | yes, and oracle `viewer` |
| `sch_files` | what a file dialog knows with no window: whole paths, a folder's entries in order, where one has been | yes, oracle `files` |
| `sch_dialog` | a question over a window, and a calendar, whose month is aether-ui's `ui.month` | |
| `sch_popups` | dialogs, calendars, tooltips, banners and radio buttons in the style in use | |
| `sch_records` | a recorded shape read back: what it covers, what lies over a point, how deep | yes |
| `sch_profile` | whose time each tick was, and which came late: what Monitor tells | yes |
| `sch_charts` | stacked bars, lines, a sparkline and a legend, in the style's colors or patterns | |
| `sch_label` | text to read, the toolkit's or drawn in a style's bitmap font | |
| `sch_options` | what can be changed of each style, written from Schevana's own lists | |
| `sch_hues`, `sch_preview` | a color's hue, saturation and lightness; a style in small | |
| `sch_saved` | the look, kept from one run to the next with `std.recoverable` | |
| `sch_text` | text wrapped in rows as Schevana's editor wraps it | yes |
