# What the port ran into, and is still open

For the maintainers of Aether, aether-ui and ae3d. What has been fixed is taken
out: the history of this file has it.

**ae3d**, as of `87dcf59`: nothing that is known.

**Aether**, as of 0.1061.0:

- In a module, a name that is imported by name loses to an earlier star that has
  it too: `import p (*)`, then `import q (who)`, and `who()` is `p`'s, with no
  error. In the main file it is `q`'s. Two imports by name of one name are no error
  anywhere: the first wins.
- A program of many closures is slow to write out as C: 12 of 16 seconds here, as
  the whole program is searched again for each.

**aether-ui**, by its API at `243b42a`:

- A screen reader on GTK isn't told of what is drawn on a canvas, as it is on a
  Mac; nor anywhere of a drawn field's text and caret.
- A widget's colors can't be turned to their opposites, but by GTK's own style
  rule. So the bell that does so is a veil elsewhere.
- An app can't make a `gpuview`'s OpenGL the one in use, to delete what it made
  there. `sch_gl` reads a pixel, which does so on the way.
- An app can't be drawn bigger or smaller than the desktop's own scale, as
  Schevana's Settings lets one choose from 100% to 300%.
