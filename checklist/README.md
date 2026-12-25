# Checklist

A list of things to do: add one, check it off, show all or a part, remove one, clear the done ones. It is Schevana's example of an app on the host's desktop, a window of GNOME's or a Mac's with nothing of Schevana's around it, and runs that way here too.

The original is [window-demo.ss](https://github.com/paul-hammant/Schevana/blob/upstream/window-demo.ss), on the `upstream` branch.

![On the desktop, in the Adwaita style; `./window-demo.sh` runs it alone](checklist.png)

*On the desktop, in the Adwaita style; `./window-demo.sh` runs it alone*

| | |
|---|---|
| Original | `window-demo.ss` |
| Port | [`app_checklist.ae`](app_checklist.ae), by hand; its rules are [`sch_checklist`](../lib/sch_checklist/module.ae) |
| Stands on | `sch_kit`, `sch_page`; `sch_desktop`'s `alone` |
| Checked by | unit `spec_checklist`; desktop, on it and alone |

## In Scheme, and in Aether

Schevana's window is drawn again each frame, from a list in a closure. Here the widgets stay, so the list is a module of its own that a spec can ask, and the window is built again when the list changes.

Schevana's:

**`window-demo.ss`**

```scheme
    (define (add!)
      (unless (blank? draft)
        (set! items (append items (list (cons draft #f))))
```

The port's:

**`lib/sch_checklist/module.ae`**

```aether
add(l: *Checklist, text: string) -> bool {
    if is_blank(text) { return false }
    l.items.push(Item { text: text, done: false })
    return true
}
```

## Running it

```bash
./build.sh
```

```bash
build/schevana --app Checklist
```

Building makes no checks, so this is the fast way too.

## How it is checked

`spec_checklist` has the rules. The desktop spec adds an item by Enter, checks one off, shows the done ones, clears them and removes one; another drives an app alone. Schevana's has an icon on the empty page and a round button to remove an item; here the page is words and the button a plain one.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py checklist
```
