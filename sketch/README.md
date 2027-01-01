# Sketch

Freehand drawing in eight colors. A stroke is plain data: a color, a width and its points.

The original is [demo/sketch.sls](https://github.com/paul-hammant/Schevana-port/blob/main/demo/sketch.sls), on the `main` branch.

![Three strokes, drawn through the driver](sketch.png)

*Three strokes, drawn through the driver*

| | |
|---|---|
| Original | `demo/sketch.sls` |
| Port | [`app_sketch.ae`](app_sketch.ae), by hand |
| Stands on | `sch_desktop`, `sch_draw`, `sch_side` |
| Checked by | looked at |

## In Scheme, and in Aether

Schevana draws it all in one procedure. The port says what the picture is made of, a line for each part, from the back to the front, and each part is a few lines of its own.

Schevana's:

**`demo/sketch.sls`**

```scheme
        'draw (lambda (win w h)
                (fill-box 0 0 w h 'bg-1)
                (for-each (lambda (s) (draw-polyline (cddr s) (car s) (cadr s)))
                          (reverse (strokes win)))
                (when current
                  (draw-polyline (cddr current) (car current) (cadr current)))
                (let* ([bar-h (sketch-toolbar-height)] [cy (/ bar-h 2)]
                       [hint "drag to draw · c clears · 1-9 width"])
                  (fill-box 0 0 w bar-h 'bg-2)
                  (let loop ([cs sketch-palette] [x 10])
                    (unless (null? cs)
                      (fill-circle (+ x 12) cy 9 (car cs))
                      (when (eq? (car cs) color)
                        (stroke-circle (+ x 12) cy 12 'text 1.5))
                      (loop (cdr cs) (+ x 28))))
                  (draw-text (max (+ 20 (* 28 (length sketch-palette)))
```

The port's:

**`sketch/app_sketch.ae`**

```aether
        drawing() {
            paper()
            strokes(s)
            stroke_now(s)
            bar()
            colors(s)
            hint()
        }
```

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
