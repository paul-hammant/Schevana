# Widgets

Every widget of the kit on one page, each doing something, with a line at the top that says what was done last. It is where a new style is looked at first.

The original is [demo/widgets.sls](https://github.com/paul-hammant/Schevana/blob/upstream/demo/widgets.sls), on the `upstream` branch ([guide](https://github.com/paul-hammant/Schevana/blob/upstream/docs/UI.md)).

![The page in the Adwaita style, light](widgets.png)

*The page in the Adwaita style, light*

| | |
|---|---|
| Original | `demo/widgets.sls` and `demo/widgets/` |
| Port | [`app_widgets.ae`](app_widgets.ae), by hand |
| Stands on | all of `sch_kit`, whose look the translated styles draw |
| Checked by | oracle `controls`, `popups`, `menus`; desktop |

## In Scheme, and in Aether

Schevana's kit is told where each widget goes, frame by frame. aether-ui lays widgets out and keeps them, so the port's page is the list of what is on it.

Schevana's:

**`demo/widgets/controls.sls`**

```scheme
                (list (widgets-width #f 'gear) ch
                      (lambda (x y w h)
                        (ui-button ui 'gear x y w h #f (say "Pressed the gear")
                                   'glyph 'gear 'tip "A glyph alone")))
                (list (widgets-width #f 'cross) ch
```

The port's:

**`widgets/app_widgets.ae`**

```aether
        heading("Notices")
        hstack(8) {
            press("Toast") callback { note(p.shell, "A toast", "accent") }
            press("Error") callback {
                note(p.shell, "Something went wrong", "red")
            }
            press("Success") callback { note(p.shell, "Done", "green") }
        }
```

## Running it

```bash
./build.sh
```

```bash
build/schevana Widgets
```

Building makes no checks, so this is the fast way too.

## How it is checked

Each control, in each state, is drawn by both in every style that has its own, and compared. The desktop spec presses them in six styles. Schevana's page shows more: its sheets aren't ported, a field of tags takes no Backspace for its last tag, and the line between two panes is the toolkit's own, which no style draws.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py widgets
```
