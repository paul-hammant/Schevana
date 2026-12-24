# Prism Relay

A puzzle: turn mirrors and splitters so that one beam lights every crystal and reaches the ring. Its chambers are made from their numbers, and each is solved before it is shown.

The original is [games/prism-relay.sls](https://github.com/paul-hammant/Schevana/blob/upstream/games/prism-relay.sls), on the `upstream` branch.

![The first chamber, before its one turn](prism_relay.png)

*The first chamber, before its one turn*

| | |
|---|---|
| Original | `games/prism-relay.sls` and `games/prism-relay/` |
| Port | [`app_prism_relay.ae`](app_prism_relay.ae), and [`glass_shader.ae`](glass_shader.ae), by hand; the bench, solver and chambers are translated, [`prism_relay.ae`](prism_relay.ae), and so is the glass, [`prism_glass.ae`](prism_glass.ae) |
| Stands on | `sch_draw`, `sch_paint` |
| Checked by | oracle `prism`, `glass`; the GPU held to the CPU; unit `spec_shaders` |

## In Scheme, and in Aether

A puzzle's maker is where one wrong comparison gives a chamber that can't be solved, and nobody would know. So the translator does it. A character is a number in Aether, and the translator says which one it was.

Schevana's:

**`games/prism-relay/board.sls`**

```scheme
  (define (prism-bounce c d)
    (case c [(#\/ #\Z) (fxxor d 3)] [else (fxxor d 1)]))
```

The port's:

**`prism_relay/prism_relay.ae`**

```aether
bounce(c: int, d: int) -> int {
    if c == 47 /* / */ || c == 90 /* Z */ {
        return d ^ 3
    }
    return d ^ 1
}
```

## Running it

```bash
./build.sh
```

```bash
build/schevana "Prism Relay"
```

A click, Space or Enter turns a piece; arrows or Tab choose one; `[` and `]` go between chambers; `r` starts again.

Building makes no checks, so this is the fast way too.

## How it is checked

The first sixteen chambers, their solutions, their light and the least turns each takes are held to Schevana's, and so is the paint of the glass, pixel by pixel; the GPU is then held to that paint. The swing of a mirror and the flourish at the end were looked at.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py prism_relay
```
