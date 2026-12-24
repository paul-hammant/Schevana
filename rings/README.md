# Rings

Six moving paints, each a function of a pixel: ripples, plasma, a Julia set, metaballs, cells and fire. A key shows one of them alone.

The original is [demo/rings.sls](https://github.com/paul-hammant/Schevana/blob/upstream/demo/rings.sls), on the `upstream` branch ([guide](https://github.com/paul-hammant/Schevana/blob/upstream/docs/SHADERS.md)).

![All six, painted by four CPU threads](rings.png)

*All six, painted by four CPU threads*

| | |
|---|---|
| Original | `demo/rings.sls` |
| Port | [`app_rings.ae`](app_rings.ae), by hand; the paints are translated, [`rings.ae`](rings.ae) |
| Stands on | `sch_crew`, which shares the rows among threads |
| Checked by | oracle `rings`; unit `spec_crew`; desktop |

## In Scheme, and in Aether

In Schevana `define-paint` compiles this Scheme for the GPU. The translator reads the same form and writes a plain function of a pixel, `let*` by `let*`.

Schevana's:

**`demo/rings.sls`**

```scheme
  (define-paint (rings-ripples x y)
    ([w fixnum] [h fixnum] [t flonum] [mx flonum] [my flonum])
    (use-shader-helpers rings-helpers)
    (let* ([fw (fixnum->flonum w)] [fh (fixnum->flonum h)]
           [px (fixnum->flonum x)] [py (fixnum->flonum y)]
           [k (fl/ 60.0 (flmin fw fh))]
           [a (dist px py (fl* 0.5 fw) (fl* 0.5 fh))]
           [b (dist px py mx my)]
           [v (fl* 0.25 (fl+ 2.0
                             (flsin (fl- (fl* k a) (fl* 4.0 t)))
                             (flsin (fl- (fl* k b) (fl* 4.0 t)))))])
      (rgb (fl* 0.6 v v) (fl+ 0.1 (fl* 0.7 v)) (fl+ 0.25 (fl* 0.75 v)))))
```

The port's:

**`rings/rings.ae`**

```aether
ripples(x: int, y: int, w: int, h: int, t: float, mx: float, my: float) -> int {
    fw = w as float
    fh = h as float
    px = x as float
    py = y as float
    k = 60.0 / fmin(fw, fh)
    a = dist(px, py, 0.5 * fw, 0.5 * fh)
    b = dist(px, py, mx, my)
    v = 0.25 * (2.0 + math.sin(k * a - 4.0 * t) + math.sin(k * b - 4.0 * t))
    return pixel_of(0.6 * v * v, 0.1 + 0.7 * v, 0.25 + 0.75 * v)
}
```

## Running it

```bash
./build.sh
```

```bash
build/schevana Rings
```

`1` to `6` show one alone, and `0` all.

Building makes no checks, so this is the fast way too.

## How it is checked

Every paint at four moments, pixel by pixel: 21,600 of them, against Schevana's shader language run on the CPU. They run at half the size here, smoothed, and not on the GPU.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py rings
```
