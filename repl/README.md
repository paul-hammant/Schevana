# REPL

A place to type Scheme that acts on the desktop around it: its windows, colors and tasks are values there. Enter runs a form once it is whole. Tab completes by where the caret is: a name by its parts, what can be called after a parenthesis, a style, a palette or a color after its quote, a file inside a string; several that fit are a list to choose from, and what is completed says how it is called. What was said can be copied, and whatever is typed or pasted goes to the form. A form is a process, which has a turn between the desktop's frames, so that an endless one holds nothing up; `(spawn 'x (lambda () ...))` begins one of its own, and `(sleep-ms 200)` waits in it. `(repl 'thread)` opens a REPL whose forms a thread evaluates.

The original is [schevana/apps/repl.sls](https://github.com/paul-hammant/Schevana-port/blob/main/schevana/apps/repl.sls), on the `main` branch ([guide](https://github.com/paul-hammant/Schevana-port/blob/main/docs/REPL.md)).

![A procedure, a mix of two theme colors, and the windows as data](repl.png)

*A procedure, a mix of two theme colors, and the windows as data*

![In the Genera style, where the text is typed in that machine's own font](repl_genera.png)

*In the Genera style, where the text is typed in that machine's own font*

| | |
|---|---|
| Original | `schevana/apps/repl.sls` |
| Port | [`app_repl.ae`](app_repl.ae), by hand; the Scheme is [`schaeme`](../lib/schaeme/module.ae), and what it can reach [`sch_world`](../lib/sch_world/module.ae) |
| Stands on | `schaeme`, `sch_proc`, `sch_vat`, `sch_edit`, `sch_write`, `sch_complete` |
| Checked by | oracle `edit`, `complete`, `syntax`, `floats`; unit `spec_schaeme`, `spec_things`, `spec_complete`, `spec_proc`, `spec_vat`, `spec_sweep`, `spec_undo`, `spec_env`; desktop |

## In Scheme, and in Aether

Schevana's REPL is Chez, which has the whole system in it. Aether is compiled, so the port brings a small Scheme of its own, and the program gives it procedures one by one: a name, how many arguments, and a block.

Schevana's:

**`schevana/core/theme.sls`**

```scheme
  (define (set-palette! name)
    (unless (assq name *palettes*)
      (errorf 'set-palette! "no theme ~s" name))
    (set-theme! 'palette name))
```

The port's:

**`lib/sch_world/module.ae`**

```aether
    give(me, e, "set-palette!", 1, 1) callback |me: *Turn, args: ptr[]| {
        name = at(args, 0).text
        if !is_palette(name) { return fail(me, "no palette ${name}") }
        change("palette", name)
        look_changed(shell())
        return nothing(me)
    }
```

## Running it

```bash
./build.sh
```

```bash
build/schevana REPL
```

A window, a task, a process or an environment that was printed is still that one: a press puts it in the form, as `(window 1)`, and a right press has what can be done with it. `(add-command! 'task "Send to review" (lambda (t) (set-task! t 'status 'review)))` adds to that, and to the menu of a card; `(filter (lambda (t) (task-ref t 'late)) (tasks-list))` asks for some of them.

Ctrl+Shift+C copies what is selected, in what was said or in the form; Ctrl+V pastes into the form; Ctrl+L clears; a right press has a menu of them. Ctrl+C stops what runs and what waits.

Building makes no checks, so this is the fast way too.

## How it is checked

1,160 random edits and the completions' ranking are held to Schevana's. The Scheme's answers in `spec_schaeme` are Chez's. The desktop spec types, runs, completes, undoes, copies and pastes, in Spine and in the bitmap fonts, and stops an endless form, in the world and on a thread. What isn't there: libraries, `syntax-case`, and redefining the running system.

## The pictures

```bash
./build.sh --driver
```

```bash
tools/shots.py repl
```
