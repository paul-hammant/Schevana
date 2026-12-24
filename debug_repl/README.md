# Debug REPL

What went wrong last at a REPL, and the procedures that were running, the innermost first.

The original is [schevana/apps/debug-repl.sls](https://github.com/paul-hammant/Schevana/blob/upstream/schevana/apps/debug-repl.sls), on the `upstream` branch ([guide](https://github.com/paul-hammant/Schevana/blob/upstream/docs/MONITORING.md)).

![A sum over a list that has a word in it, and who was adding](debug_repl.png)

*A sum over a list that has a word in it, and who was adding*

| | |
|---|---|
| Original | `schevana/apps/debug-repl.sls` |
| Port | [`app_debug_repl.ae`](app_debug_repl.ae), by hand |
| Stands on | `sch_lisp`, `sch_world` |
| Checked by | unit `spec_lisp` |

## In Scheme, and in Aether

Schevana's takes requests over a socket, so that another program can ask the running world, and goes into a frame's variables with Chez's inspector. The port's shows the last error and its trace, as a page built from blocks.

Schevana's:

**`schevana/apps/debug-repl.sls`**

```scheme
  (define (debug-repl-read! text)
    (set! *debug-repl-requests* (+ *debug-repl-requests* 1))
    (repl-read-input! text
                      (format "Debug REPL request ~a" *debug-repl-requests*)))
```

The port's:

**`debug_repl/app_debug_repl.ae`**

```aether
            title = heading("What went wrong")
            _m = paragraph(error, "ui", ink("red"), 520)
            faintly("Running, the innermost first")
            scrollview() {
                weight(1)
                vstack(4) {
                    n = 0
                    for t in sch_world.last_trace() {
                        hstack(8) {
                            _i = faintly("${n}")
                            _t = mono(t)
                        }
                        n = n + 1
                    }
                }
            }
```

## Running it

```bash
./build.sh
```

```bash
build/schevana REPL "Debug REPL"
```

Building makes no checks, so this is the fast way too.

## How it is checked

`spec_lisp` has the errors and who was running. The window was looked at. It keeps the procedures' names alone, not their variables, and there is no socket.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py debug_repl
```
