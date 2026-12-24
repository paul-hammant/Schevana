# Sketch

Freehand drawing in eight colors. A stroke is plain data: a color, a width and its points.

The original is [demo/sketch.sls](https://github.com/paul-hammant/Schevana/blob/upstream/demo/sketch.sls), on the `upstream` branch.

![Three strokes, drawn through the driver](sketch.png)

*Three strokes, drawn through the driver*

| | |
|---|---|
| Original | `demo/sketch.sls` |
| Port | [`app_sketch.ae`](app_sketch.ae), by hand |
| Stands on | `sch_desktop` and `sch_draw` alone |
| Checked by | looked at |

## In Scheme, and in Aether

All of an app that listens to the pointer. The handlers are the same three; what Scheme keeps in a list that it conses to, Aether pushes on a slice.

Schevana's:

**`demo/sketch.sls`**

```scheme
        'mouse-move (lambda (win x y)
                      (when current
                        (set-cdr! (cdr current)
                                  (cons (cons x y) (cddr current)))
                        (invalidate! win)))
        'mouse-up (lambda (win x y button)
                    (when current
                      (window-set! win 'strokes (cons current (strokes win)))
                      (set! current #f)))
        'key (lambda (win key mods)
```

The port's:

**`sketch/app_sketch.ae`**

```aether
        on_move() callback |x: float, y: float| {
            if s.drawing {
                s.now.push(Pt { x: x, y: y })
                repaint(p)
            }
        }
...
        on_release() callback |_x: float, _y: float| {
            if s.drawing {
                s.strokes.push(Stroke { color: s.color, width: s.width,
                                        points: s.now })
                s.drawing = false
                repaint(p)
            }
        }
```

(`...` stands for lines left out.)

## Running it

```bash
./build.sh
```

```bash
build/schevana Sketch
```

`1` to `9` set the width, and `c` clears.

Building makes no checks, so this is the fast way too.

## How it is checked

It was looked at, and its picture is made by the program being drawn on. No spec holds it.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py sketch
```
