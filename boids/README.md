# Boids

Craig Reynolds' flocking simulation: each bird steers by its near ones, by three rules whose strength a slider sets.

The original is [demo/boids.sls](https://github.com/paul-hammant/Schevana/blob/upstream/demo/boids.sls), on the `upstream` branch.

![150 birds, four seconds after they were scattered](boids.png)

*150 birds, four seconds after they were scattered*

| | |
|---|---|
| Original | `demo/boids.sls` |
| Port | [`app_boids.ae`](app_boids.ae), by hand; the flock is translated, [`boids.ae`](boids.ae) |
| Stands on | `flock_rules`, `sch_kit`'s sliders |
| Checked by | oracle `boids`, `rules` |

## In Scheme, and in Aether

A `do` loop over a vector of numbers, four to a bird, is the same loop over a slice. The two inner `let*`s name the same things, so the translator numbers the second ones.

Schevana's:

**`demo/boids.sls`**

```scheme
  (define (boids-keep-on-screen! flock lo hi w h)
    (do ([at 0 (fx+ at 4)]) ((fx= at (flvector-length flock)))
      (flvector-set! flock at (flmod (flvector-ref flock at) w))
      (flvector-set! flock (fx+ at 1) (flmod (flvector-ref flock (fx+ at 1)) h))
      (let* ([vx (flvector-ref flock (fx+ at 2))]
             [vy (flvector-ref flock (fx+ at 3))]
             [s2 (fl+ (fl* vx vx) (fl* vy vy))])
        (when (and (fl> s2 0.0) (fl< s2 (fl* lo lo)))
          (let ([k (fl/ lo (flsqrt s2))])
            (flvector-set! flock (fx+ at 2) (fl* vx k))
            (flvector-set! flock (fx+ at 3) (fl* vy k)))))
      (let* ([vx (flvector-ref flock (fx+ at 2))]
             [vy (flvector-ref flock (fx+ at 3))]
             [s2 (fl+ (fl* vx vx) (fl* vy vy))])
        (when (fl> s2 (fl* hi hi))
          (let ([k (fl/ hi (flsqrt s2))])
            (flvector-set! flock (fx+ at 2) (fl* vx k))
            (flvector-set! flock (fx+ at 3) (fl* vy k)))))))
```

The port's:

**`boids/boids.ae`**

```aether
keep_on_screen(flock: float[], lo: float, hi: float, w: float, h: float) {
    for (at = 0; at < flock.len; at += 4) {
        flock[at] = fmod(flock[at], w)
        flock[at + 1] = fmod(flock[at + 1], h)
        vx = flock[at + 2]
        vy = flock[at + 3]
        s2 = vx * vx + vy * vy
        if s2 > 0.0 && s2 < lo * lo {
            k = lo / math.sqrt(s2)
            flock[at + 2] = vx * k
            flock[at + 3] = vy * k
        }
        vx2 = flock[at + 2]
        vy2 = flock[at + 3]
        s22 = vx2 * vx2 + vy2 * vy2
        if s22 > hi * hi {
            k2 = hi / math.sqrt(s22)
            flock[at + 2] = vx2 * k2
            flock[at + 3] = vy2 * k2
        }
    }
}
```

## Running it

```bash
./build.sh
```

```bash
build/schevana Boids
```

`r` picks rules at random, `s` scatters, `h` shows or hides the rules, Space pauses.

Building makes no checks, so this is the fast way too.

## How it is checked

A flock of sixty is stepped by both and compared, bird by bird, to the hundredth, and so is what the rules' window does. The random kicks aren't: Schevana draws them in an order that Scheme leaves open.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py boids
```
