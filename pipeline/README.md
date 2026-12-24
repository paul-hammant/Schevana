# Pipeline

What a window draws, as the list it is: every shape is a record, colored by its kind on a tape. Dragging along the tape plays the picture up to there.

The original is [schevana/apps/pipeline.sls](https://github.com/paul-hammant/Schevana/blob/upstream/schevana/apps/pipeline.sls), on the `upstream` branch ([guide](https://github.com/paul-hammant/Schevana/blob/upstream/docs/MONITORING.md)).

![The Clock's face, all 69 of its records drawn](pipeline.png)

*The Clock's face, all 69 of its records drawn*

| | |
|---|---|
| Original | `schevana/apps/pipeline.sls` |
| Port | [`app_pipeline.ae`](app_pipeline.ae), by hand |
| Stands on | `sch_draw`'s recorder, which the oracle is built on too |
| Checked by | looked at |

## In Scheme, and in Aether

Schevana's Pipeline reads the rows it gives the GPU. The port's drawing can be run again with a recorder on, which turns each shape into a line of text; the tape is those lines.

Schevana's:

**`schevana/apps/pipeline.sls`**

```scheme
  (define (pipeline-play-toggle! v)
    (if (pipeline-view-playing v)
        (pipeline-view-playing-set! v #f)
        (let ([n (vector-length (pipeline-kept v))]
              [at (pipeline-tape-upto v)])
          (pipeline-hold! v)
          (pipeline-view-playing-set! v (if (< at n) at 0))
          (pipeline-draw-upto! v (pipeline-kept-upto
                                  v (pipeline-view-playing v))))))
```

The port's:

**`pipeline/app_pipeline.ae`**

```aether
play_to(t: *Tape, x: float) {
    n = t.records.len
    if n == 0 { return }
    k = imax(1, imin(n, ((x / LONG) * n) as int + 1))
    if k != t.upto {
        t.upto = k
        show(t)
        if k <= 400 { _s = ui.textarea_scroll_to(t.list, k - 1) }
    }
}
```

## Running it

```bash
./build.sh
```

```bash
build/schevana Clock Pipeline
```

Building makes no checks, so this is the fast way too.

## How it is checked

The recorder is what prints every line that the oracle compares, so it is well worn; the app around it was only looked at. There is no GPU tape, no heat map, and nothing plays by itself.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py pipeline
```
