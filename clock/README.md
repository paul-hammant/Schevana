# Clock

An analog clock with the time in digits under it. It is painted again as each second begins.

The original is [schevana/apps/clock.sls](https://github.com/paul-hammant/Schevana/blob/upstream/schevana/apps/clock.sls), on the `upstream` branch.

![The Clock in the Spine style, its title up the left side](clock.png)

*The Clock in the Spine style, its title up the left side*

| | |
|---|---|
| Original | `schevana/apps/clock.sls` |
| Port | [`app_clock.ae`](app_clock.ae), by hand; the face is translated, [`clock_face.ae`](clock_face.ae) |
| Stands on | `sch_desktop`, `sch_draw`, `sch_clock` |
| Checked by | oracle `clock`; unit `spec_clock`; desktop |

## In Scheme, and in Aether

The smallest app, and so the clearest view of how one is made. Schevana gives `open-window` a property list of handlers; the port says the same in a block, where each handler is a line that begins with what it is for.

Schevana's:

**`schevana/apps/clock.sls`**

```scheme
      (open-window "Clock"
        'size '(230 . 260)
        'min-size '(120 . 140)
        'open next-second!
        'close (lambda (win) (set! open? #f))
        'draw (lambda (win w h) (draw-clock-face shown w h))))))
```

The port's:

**`clock/app_clock.ae`**

```aether
    content(p) {
        surface() callback |w: float, h: float| {
            clock_face.draw(sch_clock.here().at, w, h)
        }
        each(100) callback {
            now = sch_clock.here().at.second
            if now != shown {
                shown = now
                repaint(p)
            }
        }
    }
```

## Running it

```bash
./build.sh
```

```bash
build/schevana Clock
```

Building makes no checks, so this is the fast way too.

## How it is checked

The face is drawn by both at the same moments and sizes, and compared shape by shape. `spec_clock` has the words for a date and a time.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py clock
```
