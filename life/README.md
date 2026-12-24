# Life

Conway's Game of Life on a grid that is drawn on with the pointer, at up to as many generations a second as it can.

The original is [demo/life.sls](https://github.com/paul-hammant/Schevana/blob/upstream/demo/life.sls), on the `upstream` branch ([guide](https://github.com/paul-hammant/Schevana/blob/upstream/docs/THREADS.md)).

![Some fifty generations from a random start](life.png)

*Some fifty generations from a random start*

| | |
|---|---|
| Original | `demo/life.sls` |
| Port | [`app_life.ae`](app_life.ae), by hand; the generation is translated, [`life.ae`](life.ae) |
| Stands on | `sch_crew` |
| Checked by | oracle `life`; unit `spec_crew` |

## In Scheme, and in Aether

A worklet is Scheme that a worker thread may run: it touches only what it is handed. That is what an Aether thread needs too, so it carries over whole; the named `let` that slides three columns along becomes a `while`.

Schevana's:

**`demo/life.sls`**

```scheme
          (let loop ([x 0] [left (col last-x)] [here (col 0)])
            (when (fx< x cols)
              (let* ([right (col (if (fx= x last-x) 0 (fx+ x 1)))]
                     [i (fx+ mid x)]
                     [self (bytevector-u8-ref grid i)]
                     [n (fx- (fx+ left here right) self)]
                     [alive (if (or (fx= n 3) (and (fx= n 2) (fx= self 1)))
                                1
                                0)])
                (bytevector-u8-set! next i alive)
                (bytevector-u32-native-set! pix (fx* 4 i)
                                            (if (fx= alive 1) live dead))
                (loop (fx+ x 1) here right))))))))
```

The port's:

**`life/life.ae`**

```aether
        while x < cols {
            right = step_rows_col(grid, dn, up, mid, if x == last_x { 0 } else { x + 1 })
            i = mid + x
            self_ = grid[i] as int
            n = left + here + right - self_
            alive = if n == 3 || n == 2 && self_ == 1 { 1 } else { 0 }
            next[i] = alive
            put_pixel(pix, 4 * i, if alive == 1 { live } else { dead })
            x = x + 1
            left = here
            here = right
        }
```

## Running it

```bash
./build.sh
```

```bash
build/schevana Life
```

Space pauses, `n` steps, `r` starts at random, `c` clears, `h` shows or hides the controls.

Building makes no checks, so this is the fast way too.

## How it is checked

A grid's seeding, its generations and its pixels are held to Schevana's, cell by cell, with the rows done in two shares as threads do them. The controls were looked at.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py life
```
