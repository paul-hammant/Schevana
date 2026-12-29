# What is left

What the port hasn't yet, or could become. What stands in the way in Aether,
aether-ui and ae3d is in [GAPS.md](GAPS.md), and what differs from Schevana for
good is in [CHECK.md](CHECK.md#what-differs-from-schevana).

## To finish the port

- [ ] **The file dialog**, which the styles draw
  ([file-dialog.sls](https://github.com/paul-hammant/Schevana/blob/upstream/schevana/desktop/file-dialog.sls)).
  The toolkit's own opens now.
- [ ] **A handler that never ends** holds up the desktop. Schevana stops one that
  takes too long.
- [ ] **Drop-down lists** chosen from by letting go of the press that opened
  them, in the styles whose menus are.
- [ ] **Pipeline**: its loupe, its shots that pop out, and the atlas of glyphs.
- [ ] **The REPL's icon** in its title, by the kind of its environment.
- [ ] **The backlog's four tasks** whose descriptions Schevana reads from files.
- [ ] **Vulkan as the way the paints are drawn** if nothing is said, once it has
  been looked at on a real screen; and then whether OpenGL is still wanted.
- [ ] **macOS and Windows**: neither has been tried.

## The Scheme, as a thing of its own

`sch_lisp` is the REPL's Scheme: an interpreter in Aether, with `sch_prelude`
and a few words of `sch_core`, and nothing of the desktop's or in C. It isn't
Schevana's, which is Chez. What it is good for elsewhere is a script inside of
another program: the program says how many steps it may take and may stop it,
gives it procedures of its own with a line each, nests environments, and can run
it in an actor.

It has proper tail calls, `call/cc` that can be entered again, `guard` and
`raise`, quasiquotes, and `syntax-rules`. It could go into Aether's `contrib/`,
or be a package for `ae add`, after this:

- [ ] A name of its own, no word of the desktop's in it, and what it takes from
  `sch_core` brought along.
- [ ] Vectors, characters, hashtables, `set-car!` and records.
- [ ] `values` and what receives them, `dynamic-wind`, parameters,
  `with-exception-handler`, promises, `eval`, and ports onto strings.
- [ ] Macros that are hygienic: a macro's own `tmp` is taken for its user's now.
- [ ] Whole numbers of any size, and fractions: `(/ 1 3)` is 0.333 now.
- [ ] Speed: `(fib 25)` takes some 570 ms, where Chez takes half of one. It walks
  trees; what it knows of a name before it runs could be worked out once.
- [ ] A named subset of R7RS-small, with a table of what is in it, and a suite
  that Chez is held to as well.
