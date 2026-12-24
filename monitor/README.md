# Monitor

How the desktop does: its facts and windows, a bar for each frame with who spent the time, the frames that came late with what made them so, and the platform.

The original is [schevana/apps/monitor.sls](https://github.com/paul-hammant/Schevana/blob/upstream/schevana/apps/monitor.sls), on the `upstream` branch ([guide](https://github.com/paul-hammant/Schevana/blob/upstream/docs/MONITORING.md)).

![The Ticks tab, with Rings open: six paints on the CPU make every frame late, and it says who](monitor.png)

*The Ticks tab, with Rings open: six paints on the CPU make every frame late, and it says who*

| | |
|---|---|
| Original | `schevana/apps/monitor.sls` |
| Port | [`app_monitor.ae`](app_monitor.ae), by hand; the history is [`sch_profile`](../lib/sch_profile/module.ae) |
| Stands on | `sch_profile`, `sch_charts`, `sch_table` |
| Checked by | oracle `charts`; unit `spec_profile`; desktop |

## In Scheme, and in Aether

When is a frame late? Past one and a half periods, in both. Schevana leaves out the wait for the screen, which its own GPU layer tells it of; the port has nobody to ask, and says so in its chart's legend.

Schevana's:

**`schevana/services/profile.sls`**

```scheme
  (define (profile-tick-late? seq period-ns)
    (fx> (fx* 2 (fx- (profile-tick-ns seq 'ns)
                     (profile-tick-phase-ns seq 'vsync-wait)))
         (fx* 3 period-ns)))
```

The port's:

**`lib/sch_profile/module.ae`**

```aether
is_late(p: *Profile, seq: long, period: long) -> bool {
    return 2 * tick_ns(p, seq) > 3 * period
}
```

## Running it

```bash
./build.sh
```

```bash
build/schevana Monitor Rings
```

Building makes no checks, so this is the fast way too.

## How it is checked

The charts are held to Schevana's in six styles. The profiler reads no clock, so its specs move time by hand: rates, late frames, what is kept of a long run. A control's own work, the toolkit's and the wait are one band, as nothing can tell them apart; there are no processes to list.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py monitor
```
