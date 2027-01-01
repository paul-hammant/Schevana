# Clock

An analog clock with the time in digits under it. It is painted again as each second begins.

The original is [schevana/apps/clock.sls](https://github.com/paul-hammant/Schevana-port/blob/main/schevana/apps/clock.sls), on the `main` branch.

![The Clock in the Spine style, its title up the left side](clock.png)

*The Clock in the Spine style, its title up the left side*

| | |
|---|---|
| Original | `schevana/apps/clock.sls` |
| Port | [`app_clock.ae`](app_clock.ae), by hand, and the face: [`clock_face.ae`](clock_face.ae), of the parts in [`face_parts.ae`](face_parts.ae) |
| Stands on | `sch_desktop`, `sch_draw`, `sch_clock` |
| Checked by | oracle `clock`; unit `spec_clock`; desktop |

## In Scheme, and in Aether

The smallest app, and so the clearest view of how one is made. Schevana paints its face in one procedure, from the back to the front. The port says what the face is made of, a line for each part, and each is drawn at whatever time and size there is then.

Schevana's:

**`schevana/apps/clock.sls`**

```scheme
        (fill-box 0 0 w h 'bg-1)
        (fill-glow cx cy (* r 1.6) (alpha 'accent 0.10))
        (fill-circle cx cy (+ r 8) 'bg-2)
        (stroke-circle cx cy (+ r 8) 'window-border 2)
        (do ([i 0 (+ i 1)]) ((= i 60))
          (let* ([a (* i (/ pi 30))] [major? (= 0 (mod i 5))]
                 [r1 (if major? (- r 10) (- r 4))])
            (draw-line (+ cx (* r1 (sin a))) (- cy (* r1 (cos a)))
                       (+ cx (* r (sin a))) (- cy (* r (cos a)))
                       (if major? 'text 'text-faint) (if major? 2.5 1))))
        (hand (* (+ (mod hh 12) (/ mm 60)) (/ pi 6)) (* r 0.52) 'text 5)
        (hand (* (+ mm (/ ss 60)) (/ pi 30)) (* r 0.78) 'text-dim 3.5)
        (hand (* ss (/ pi 30)) (* r 0.86) 'red 1.5)
        (fill-circle cx cy 5 'red)
        (text-draw-centered 0 (- h digital-h) w digital-h
                            (format "~2,'0d:~2,'0d:~2,'0d" hh mm ss)
                            'text-dim 'mono))]))
```

The port's:

**`clock/clock_face.ae`**

```aether
clock_face() -> *Face {
    return face() {
        dial()
        for minute in 0..60 { minute_mark(minute) }
        hour_hand()
        minute_hand()
        second_hand()
        center_pin()
        digits()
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
