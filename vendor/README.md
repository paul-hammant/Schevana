# Vendored

Each came in as one commit of its upstream tree, untouched, so its git tree
hash is upstream's; what the ports needed changed is in later commits of its
own.

| Folder | From | At | Changed here |
|---|---|---|---|
| `aether` | [aether-lang-dev/aether](https://github.com/aether-lang-dev/aether) (MIT) | `fc48763248c7` (0.1023.0) | nothing |
| `aether-ui` | [aether-lang-dev/aether-ui](https://github.com/aether-lang-dev/aether-ui) (MIT, and the notices in its README) | `ac12515da3ef` | `zstack_raise`, `canvas_waits_for_focus`; a text area's and a picker's colors, and a text field's height, in GTK (its `CHANGELOG.md`) |

ae3d isn't here: Boids 3D, the one app in three dimensions, projects its own
birds in the shaders it is translated from.

`git log -- vendor/aether-ui` lists the changes, each fit to send upstream.
