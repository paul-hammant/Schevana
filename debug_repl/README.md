# Debug REPL

A way to talk to the world from outside, in plain sight: while its window is open a local socket takes Scheme from a debugger or an agent, evaluates it in the world as a process, and answers with one datum; the window shows every request and answer. And what went wrong last at a REPL, and the procedures that were running, the innermost first, each with its variables as they were. A form typed here is evaluated among the variables of the one that is chosen: it reads them, and can set them.

The original is [schevana/apps/debug-repl.sls](https://github.com/paul-hammant/Schevana/blob/upstream/schevana/apps/debug-repl.sls), on the `upstream` branch ([guide](https://github.com/paul-hammant/Schevana/blob/upstream/docs/MONITORING.md)).

![A sum over a list that has a word in it: who was adding, what was left to add, and two questions put to that frame](debug_repl.png)

*A sum over a list that has a word in it: who was adding, what was left to add, and two questions put to that frame*

| | |
|---|---|
| Original | `schevana/apps/debug-repl.sls` |
| Port | [`app_debug_repl.ae`](app_debug_repl.ae), by hand; an answer is written by [`sch_wire`](../lib/sch_wire/module.ae) |
| Stands on | `schaeme`, `sch_world`, `sch_proc`, `sch_vat`, `sch_wire`; Aether's `std.tcp` |
| Checked by | unit `spec_wire`, `spec_schaeme`, `spec_copy`, `spec_vat`; desktop |

## In Scheme, and in Aether

Schevana's takes requests over a socket, so that another program can ask the running world, and so does the port's: the window's clock asks the socket who has come, reads what has arrived, and runs a request once its sender stops writing. The port adds what a compiled program has no debugger for: the last error and its trace, with the frames kept so that a form can be evaluated in one.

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
ask(l: *Look) {
    form = string.trim(written(l.form))
    if form == "" { return }
    write(l.form, "")
    tell(l, "${l.frame}> ${form}", "text")
    was = l.seen
    sch_world.ask_frame(l.frame, form, pane_id(l.pane)) callback |printed: string, value: string, error: string| {
        // (another error may have come in between, with frames of its own)
        if l.seen != was { return }
        if printed != "" { tell(l, printed, "text-dim") }
        if error != "" { tell(l, error, "red") } else if value != "" { tell(l, value, "green") }
        show_said(l)
    }
    show_said(l)
}
```

## Running it

```bash
./build.sh
```

```bash
build/schevana REPL "Debug REPL"
```

From outside, with the window open:

```bash
printf '(map window-title (windows))' | nc -UN $XDG_RUNTIME_DIR/schevana-debug.sock
```

`SCHEVANA_DEBUG_SOCK` names another place for the socket.

Building makes no checks, so this is the fast way too.

## How it is checked

`spec_schaeme` has the errors, who was running and with what. The desktop spec makes an error at the REPL and finds its cause here. `spec_copy` keeps the frames of what went wrong through the sweeps after it, and `spec_vat` goes into a thread's. The desktop spec asks a frame for its variable; and it sends Scheme through the socket with `nc`, reads the answers, sees the world changed, and finds the socket gone with the window. It sends one that never ends, too, and has it killed past its time.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py debug_repl
```
