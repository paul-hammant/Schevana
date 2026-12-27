# Boids 3D

A flock in space, over water, against an evening sky. In Schevana it is all shaders: a step of the flock, each bird's place on the screen, the birds that each tile holds, and the sky. Here the GPU paints the sky and the birds and steps the flock, and the CPU does the rest.

The original is [demo/boids3d.sls](https://github.com/paul-hammant/Schevana/blob/upstream/demo/boids3d.sls), on the `upstream` branch ([guide](https://github.com/paul-hammant/Schevana/blob/upstream/docs/SHADERS.md)).

![A thousand birds, some seconds after they were scattered](boids3d.png)

*A thousand birds, some seconds after they were scattered*

| | |
|---|---|
| Original | `demo/boids3d.sls` and `demo/boids3d/` |
| Port | [`app_boids3d.ae`](app_boids3d.ae) and [`flight.ae`](flight.ae) and [`evening_shader.ae`](evening_shader.ae) and [`steering_shader.ae`](steering_shader.ae), by hand; the shaders are translated, [`boids3d.ae`](boids3d.ae), [`evening.ae`](evening.ae) and [`steering.ae`](steering.ae) |
| Stands on | `sch_paint`, `sch_crew`, `flock_rules` |
| Checked by | oracle `boids3d`, `rules`; the GPU held to the CPU; unit `spec_flight`, `spec_shaders`, `spec_crew` |

## In Scheme, and in Aether

A procedure inside a shader closes over the pixel it is for. Aether's functions have no inner ones, so the translator lifts each out and hands it what it used. This one makes the noise that the clouds are of.

Schevana's:

**`demo/boids3d/shaders.sls`**

```scheme
    (define (hash i j)
      (let* ([a (fract (fl* i 0.1031))]
             [b (fract (fl* j 0.1031))]
             [d (fl+ (fl* a (fl+ b 33.33))
                     (fl+ (fl* b (fl+ a 33.33)) (fl* a (fl+ a 33.33))))])
        (fract (fl* (fl+ (fl+ a d) (fl+ b d)) (fl+ a d)))))
...
    (define (noise u v period)
      (let* ([i (flfloor u)] [j (flfloor v)]
             [su (smooth (fl- u i))] [sv (smooth (fl- v j))]
             [i0 (wrap i period)] [i1 (wrap (fl+ i 1.0) period)]
             [j1 (fl+ j 1.0)])
        (mix (mix (hash i0 j) (hash i1 j) su)
             (mix (hash i0 j1) (hash i1 j1) su)
             sv)))
    ;; an angle brought within half a turn either way
```

The port's:

**`boids3d/evening.ae`**

```aether
view_noise(u2: float, v2: float, period2: float) -> float {
    i = floor(u2)
    j3 = floor(v2)
    su = view_smooth(u2 - i)
    sv = view_smooth(v2 - j3)
    i0 = view_wrap(i, period2)
    i1 = view_wrap(i + 1.0, period2)
    j1_ = j3 + 1.0
    return view_mix_(view_mix_(view_hash(i0, j3), view_hash(i1, j3), su), view_mix_(view_hash(i0, j1_), view_hash(i1, j1_), su), sv)
}
...
view_hash(i2: float, j4: float) -> float {
    a4 = view_fract(i2 * 0.1031)
    b2 = view_fract(j4 * 0.1031)
    d2 = a4 * (b2 + 33.33) + (b2 * (a4 + 33.33) + a4 * (a4 + 33.33))
    return view_fract((a4 + d2 + (b2 + d2)) * (a4 + d2))
}
```

(`...` stands for lines left out.)

## Running it

```bash
./build.sh
```

```bash
build/schevana "Boids 3D"
```

Drag to turn; `r` picks rules at random, `s` scatters, `h` shows or hides the rules.

Building makes no checks, so this is the fast way too.

## How it is checked

A flock's steps, the birds' places and the sky's pixels are held to Schevana's shaders, run on the CPU by both; then the GPU is held to the same sky, and its step of 4,096 birds to the threads': 32,768 numbers, none off by more than 2 in 1,000 of itself. The step is no compute shader, as ae3d's kernels need Vulkan and aether-ui's view is OpenGL: the translator writes it as a function of one number of the next flock, and a pixel shader paints them into a picture that is read back. It takes up to 4,096 birds, as Schevana does, or 2,000 on a machine with no GPU, which steps them on threads. The birds of each tile are found bird by bird, not tile by tile as a GPU would, and a unit spec holds the lists to the shader's.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py boids3d
```
