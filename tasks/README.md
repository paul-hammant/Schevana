# Tasks

A task board: columns by status whose cards are dragged, a list sorted by any column, or a tree of what waits for what. A search, filters, and the chosen task's details with its checklist and due date go with it.

The original is [schevana/apps/tasks.sls](https://github.com/paul-hammant/Schevana/blob/upstream/schevana/apps/tasks.sls), on the `upstream` branch.

![The backlog that Schevana's demo has, as a board, in the Spine style](tasks.png)

*The backlog that Schevana's demo has, as a board, in the Spine style*

![The same tasks as a tree of what waits for what, in the Mac style](tasks_mac.png)

*The same tasks as a tree of what waits for what, in the Mac style*

| | |
|---|---|
| Original | `schevana/apps/tasks.sls` |
| Port | [`app_tasks.ae`](app_tasks.ae), by hand; the board itself is [`sch_tasks`](../lib/sch_tasks/module.ae) |
| Stands on | `sch_board`, `sch_cards`, `sch_task_board`, `sch_table`, `sch_dialog`, `sch_month`; the backlog is translated |
| Checked by | oracle `boards`, `cards`, `tables`; unit `spec_tasks`, `spec_lanes`, `spec_month`; desktop |

## In Scheme, and in Aether

Schevana makes a task with one call and a property list. In Aether a task is a block, and what is said of it is a line each: the same words, in the language's own idiom. The translator writes this file.

Schevana's:

**`demo/backlog.sls`**

```scheme
   (add-task! "HiDPI: draw from outlines at any scale"
              'status 'done
              'priority 'high
              'assignee "Claude"
              'tags '("render")
              'description "Everything is drawn from outlines at the scale, so \
                            text and shapes stay sharp at 125, 150 or 200%.")
```

The port's:

**`lib/sch_backlog/module.ae`**

```aether
    task(b, "HiDPI: draw from outlines at any scale") {
        status("done")
        priority("high")
        assignee("Claude")
        tagged("render")
        about("Everything is drawn from outlines at the scale, so text and shapes stay sharp at 125, 150 or 200%.")
    }
```

## Running it

```bash
./build.sh
```

```bash
build/schevana Tasks
```

Arrows choose a card and Shift with them moves it; `n` adds one, `/` searches, `v` goes between Board, List and Tree.

Building makes no checks, so this is the fast way too.

## How it is checked

The cards, the columns, the table's cells and their sorting are drawn by both and compared, in nine styles. The rules (what waits for what, moving, copying) and where a dragged card lands have unit specs. The desktop spec adds, drags, dates and deletes tasks in the running program. The details panel's layout was looked at.

## The pictures

```bash
./build.sh --driver
```

```bash
tools/shots.py tasks
```
