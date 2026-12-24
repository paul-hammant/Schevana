# Springies

Masses joined by springs that hang, bounce and can be pulled about: a ball, a tire and a snake.

The original is [demo/springies.sls](https://github.com/paul-hammant/Schevana/blob/upstream/demo/springies.sls), on the `upstream` branch.

![The ball: 24 masses and 60 springs](springies.png)

*The ball: 24 masses and 60 springs*

| | |
|---|---|
| Original | `demo/springies.sls` |
| Port | [`app_springies.ae`](app_springies.ae), by hand; the physics is translated, [`springies.ae`](springies.ae) |
| Stands on | `sch_kit`'s sliders |
| Checked by | oracle `springies` |

## In Scheme, and in Aether

The Runge-Kutta step, where Scheme is at its best: states are added and scaled as if they were numbers. Aether's lists are made step by step, so it comes out longer; it is also the kind of code where a slip by hand is hard to see.

Schevana's:

**`demo/springies.sls`**

```scheme
  (define (springies-rk4 rate s h)
    (let* ([k1 (rate s)]
           [k2 (rate (state+ s (state* k1 (/ h 2.0))))]
           [k3 (rate (state+ s (state* k2 (/ h 2.0))))]
           [k4 (rate (state+ s (state* k3 h)))])
      (state+ s (state* (state+ k1 (state* k2 2.0) (state* k3 2.0) k4)
                        (/ h 6.0)))))
```

The port's:

**`springies/springies.ae`**

```aether
step(particles: Particle[], springs2: Spring[], gravity2: Vec, dt: float,
        w: float, h: float) -> Particle[] {
    items = make([]Particle, 0)
    let it: Particle[] = []
    k1 = step_rate(gravity2, springs2, particles)
    let k2: Particle[] = []
    items2 = make([]Particle[], 0)
    items2.push(state_times(k1, dt / 2.0))
    k2 = step_rate(gravity2, springs2, state_plus(particles, items2))
    let k3: Particle[] = []
    items3 = make([]Particle[], 0)
    items3.push(state_times(k2, dt / 2.0))
    k3 = step_rate(gravity2, springs2, state_plus(particles, items3))
    let k4: Particle[] = []
    items4 = make([]Particle[], 0)
    items4.push(state_times(k3, dt))
    k4 = step_rate(gravity2, springs2, state_plus(particles, items4))
    items5 = make([]Particle[], 0)
    items6 = make([]Particle[], 0)
    items6.push(state_times(k2, 2.0))
    items6.push(state_times(k3, 2.0))
    items6.push(k4)
    items5.push(state_times(state_plus(k1, items6), dt / 6.0))
    it = state_plus(particles, items5)
    for p in it {
        items.push(particle_bounce(p, w, h))
    }
    return items
}
```

## Running it

```bash
./build.sh
```

```bash
build/schevana Springies
```

`1` to `3` choose a model, `r` puts it back, `g` turns gravity on or off, `k` kicks it; drag a mass to pull it.

Building makes no checks, so this is the fast way too.

## How it is checked

The ball and the tire fall, bounce and are pulled about in both, and every mass is compared. The snake isn't, and neither are the random kicks, which Schevana draws in an order that Scheme leaves open.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py springies
```
