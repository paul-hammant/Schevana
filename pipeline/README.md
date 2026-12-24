# Pipeline

What a window draws, as the list it is. Every shape is a record with a mark on the tape, as tall as what it may cover is big. Play, or a drag along the tape, draws the picture up to there; a press on the picture says what may touch that point.

The original is [schevana/apps/pipeline.sls](https://github.com/paul-hammant/Schevana/blob/upstream/schevana/apps/pipeline.sls), on the `upstream` branch ([guide](https://github.com/paul-hammant/Schevana/blob/upstream/docs/MONITORING.md)).

![What touches the hub of the Clock: five shapes, the hour hand on top](pipeline.png)

*What touches the hub of the Clock: five shapes, the hour hand on top*

![Heat, over Fireflies: its grass is fifty shapes deep](pipeline_heat.png)

*Heat, over Fireflies: its grass is fifty shapes deep*

| | |
|---|---|
| Original | `schevana/apps/pipeline.sls` |
| Port | [`app_pipeline.ae`](app_pipeline.ae), by hand; a record is read back by [`sch_records`](../lib/sch_records/module.ae) |
| Stands on | `sch_draw`'s recorder, which the oracle is built on too, `sch_records`, `sch_table` |
| Checked by | unit `spec_records`; desktop |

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
play_or_stop(t: *Tape) {
    if t.records.len == 0 { return }
    t.playing = !t.playing
    if t.playing && t.upto < 0 { t.upto = 0 }
    show(t)
}
...
play_on(t: *Tape) {
    draw_upto(t, t.upto + imax(1, t.records.len / STEPS))
    if t.upto < 0 {
        t.playing = false
        show(t)
    }
}
```

(`...` stands for lines left out.)

## Running it

```bash
./build.sh
```

```bash
build/schevana Clock Pipeline
```

Space plays or stops, the arrows go shape by shape, Home and End to either end, and Escape asks nothing.

Building makes no checks, so this is the fast way too.

## How it is checked

`spec_records` has what each kind of shape may cover, what lies over a point and how deep. The desktop spec asks of a point and plays a picture to its end. A shape may touch less than the box around it, and a text's width is a guess. It has one window at a time and no screen's river, no costs by drawer, and no GPU to look into.

## The pictures

```bash
./build.sh --driver
```

```bash
tools/shots.py pipeline
```
