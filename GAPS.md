# What the port ran into, and is still open

For the maintainers of Aether, aether-ui and ae3d. What has been fixed is taken
out: the history of this file has it.

**Aether**, as of 0.1057.0, and **ae3d**, as of `87dcf59`: nothing that is known.

**aether-ui**, by its API at `4dc8144`:

- A screen reader isn't told of what is drawn on a canvas, nor of a drawn field's
  text and caret. (`canvas_semantics` tells the driver.)
- A widget's colors can't be turned to their opposites, but by GTK's own style
  rule. So the bell that does so is a veil elsewhere.
- An app can't make a `gpuview`'s OpenGL the one in use, to delete what it made
  there. `sch_gl` reads a pixel, which does so on the way.
- An app can't be drawn bigger or smaller than the desktop's own scale, as
  Schevana's Settings lets one choose from 100% to 300%.
