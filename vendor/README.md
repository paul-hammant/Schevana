# Vendored

Each came in as one commit of its upstream tree, untouched, so its git tree
hash is upstream's; what the ports needed changed is in later commits of its
own.

| Folder | From | At | Changed here |
|---|---|---|---|
| `aether` | [aether-lang-dev/aether](https://github.com/aether-lang-dev/aether) (MIT) | `5ee11d532edb` (0.1029.0) | nothing |
| `aether-ui` | [aether-lang-dev/aether-ui](https://github.com/aether-lang-dev/aether-ui) (MIT, and the notices in its README) | `956812387c07` | the driver's `/widgets` stays JSON when a long text is cut inside a character |
| `ae3d` | [aether-lang-dev/ae3d](https://github.com/aether-lang-dev/ae3d) (MIT; its `NOTICE`) | `1044cb50967d` | nothing, but it is two modules of the engine: `ae3d.gpu`, which writes a quote out as a shader, and `ae3d.shaderlib`, the words of one |

A change made here is a commit of its own after the vendoring one, so that
`git log -- vendor/aether-ui` lists them, each fit to send upstream.
