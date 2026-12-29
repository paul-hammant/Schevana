# Vendored

Each came in as one commit of its upstream tree, untouched, so its git tree
hash is upstream's; what the ports needed changed is in later commits of its
own.

| Folder | From | At | Changed here |
|---|---|---|---|
| `aether` | [aether-lang-dev/aether](https://github.com/aether-lang-dev/aether) (MIT) | `da56e7f97277` (0.1040.0) | a statement's temporary leaves the unwind journal when it is destroyed |
| `aether-ui` | [aether-lang-dev/aether-ui](https://github.com/aether-lang-dev/aether-ui) (MIT, and the notices in its README) | `d5fc06929d60` | nothing; its submodule, `deps/ae2d`, is the next line |
| `ae2d` | [aether-lang-dev/ae2d](https://github.com/aether-lang-dev/ae2d) (MIT; its `THIRD_PARTY_LICENSES.md`) | `cb746a26ed2c` | nothing, but it is the package alone, which aether-ui's `vg` draws with: its tests have a picture under the GPL |
| `ae3d` | [aether-lang-dev/ae3d](https://github.com/aether-lang-dev/ae3d) (MIT; its `NOTICE`) | `f3a22aed0516` | nothing, but it is eleven modules of the engine and four files of its native code: `ae3d.gpu`, which writes a quote out as a shader, `ae3d.shaderlib`, the words of one, `ae3d.glpass`, which draws it with OpenGL and began as this port's `sch_gpu`, `ae3dui.panel`, which does with Vulkan or Metal, and what those two stand on |

A change made here is a commit of its own after the vendoring one, so that
`git log -- vendor/aether-ui` lists them, each fit to send upstream.
