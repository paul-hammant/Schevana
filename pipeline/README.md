# Pipeline

What the desktop draws, as the list it is. Every shape is a record, and each has a drawer: the wallpaper, a window's frame, what a window draws, a bar. The small screen shows the screen, or who drew each record, each one's kind, how many lie over each part, or what changed since the frame before; a press on it says what may touch that point. The wheel zooms it, a drag moves it, a loupe magnifies the window's own pixels at the pointer, and it pops out to a window of its own. The Tape has a mark for each record, with a lane for its drawer and one for its kind, and Play draws the screen record by record. Five stages go with them: the drawers and their records, what each drawer cost, the course of a tick, the selected record decoded, with its shader if the GPU paints it, and what the program holds. At the bottom is the River, a column for each of the desktop's last ticks.

The original is [schevana/apps/pipeline.sls](https://github.com/paul-hammant/Schevana/blob/upstream/schevana/apps/pipeline.sls), on the `upstream` branch ([guide](https://github.com/paul-hammant/Schevana/blob/upstream/docs/MONITORING.md)).

![The screen by drawer, and the 35 records that may touch a point of the Pipeline's own frame](pipeline.png)

*The screen by drawer, and the 35 records that may touch a point of the Pipeline's own frame*

![Heat, with Fireflies open: its grass is fifty shapes deep](pipeline_heat.png)

*Heat, with Fireflies open: its grass is fifty shapes deep*

| | |
|---|---|
| Original | `schevana/apps/pipeline.sls` |
| Port | [`app_pipeline.ae`](app_pipeline.ae), by hand; a record is read back by [`sch_records`](../lib/sch_records/module.ae) |
| Stands on | `sch_draw`'s recorder, which the oracle is built on too, `sch_records`, `sch_table`, `sch_profile` |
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
    t.began = os.now_monotonic_ms()
    t.began_at = t.upto
    show(t)
}
...
play_on(t: *Tape) {
    gone = (os.now_monotonic_ms() - t.began) as int
    draw_upto(t, t.began_at + imax(1, t.records.len * gone / PLAY_MS))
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

`spec_records` has what each kind of shape may cover, what lies over a point and how deep, whose each record is, what a drawer cost and what changed. The desktop spec asks of a point, leaves a drawer out, goes through the stages, holds the River and plays the screen to its end. A shape may touch less than the box around it, and a text's width is a guess. A window of widgets is the toolkit's to draw, so only its frame is here. Its River is of the desktop's ticks, not of the screen's refreshes. A paint that the GPU runs is one record, with its shader; nothing else here has one. There is no pop-out or loupe and no atlas; Memory is the program's, not the GPU's.

## The pictures

```bash
./build.sh --driver
```

```bash
tools/shots.py pipeline
```
