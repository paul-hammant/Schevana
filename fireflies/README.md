# Fireflies

A game: a jar follows the pointer at dusk and catches the fireflies that are lit. A moth cracks the jar, and after three cracks it breaks.

The original is [games/fireflies.sls](https://github.com/paul-hammant/Schevana/blob/upstream/games/fireflies.sls), on the `upstream` branch.

![Four seconds into the first level](fireflies.png)

*Four seconds into the first level*

| | |
|---|---|
| Original | `games/fireflies.sls` |
| Port | [`app_fireflies.ae`](app_fireflies.ae), 30 lines by hand; the game is translated, [`fireflies.ae`](fireflies.ae) |
| Stands on | `sch_desktop`, `sch_draw` |
| Checked by | oracle `fireflies` |

## In Scheme, and in Aether

A record with setters becomes a struct whose fields are set, and a `for-each` over the bugs a loop. A rule of the game reads much the same.

Schevana's:

**`games/fireflies.sls`**

```scheme
  (define (fireflies-touch! g)
    (for-each
     (lambda (b)
       (when (< (fireflies-from-jar g b) fireflies-reach)
         (cond
           [(not (fireflies-bug-moth? b))
            (when (> (fireflies-glow g b) 0.5) (fireflies-catch! g b))]
           [(zero? (fireflies-state-hurt g))
            (fireflies-state-lives-set! g (- (fireflies-state-lives g) 1))
            (fireflies-state-hurt-set! g 1.2)
            (fireflies-place! g b)])))
     (fireflies-state-bugs g)))
```

The port's:

**`fireflies/fireflies.ae`**

```aether
touch(g: *State) {
    for each in g.bugs {
        b = each as *Bug
        if from_jar(g, b) < reach as float {
            if !b.is_moth {
                if glow(g, b) > 0.5 {
                    catch_(g, b)
                }
            } else {
                if g.hurt == 0.0 {
                    g.lives = g.lives - 1
                    g.hurt = 1.2
                    place(g, b)
                }
            }
        }
    }
}
```

## Running it

```bash
./build.sh
```

```bash
build/schevana Fireflies
```

The pointer or the arrows move the jar.

Building makes no checks, so this is the fast way too.

## How it is checked

One long game is played by both from the same seed, with the same moves, and its bugs, its score and its drawing are compared. The window around it was looked at.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py fireflies
```
