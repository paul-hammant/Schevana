# Vendored

Each came in as one commit of its upstream tree, untouched, so its git tree
hash is upstream's; what the ports needed changed is in later commits of its
own.

| Folder | From | At | Changed here |
|---|---|---|---|
| `aether` | [aether-lang-dev/aether](https://github.com/aether-lang-dev/aether) (MIT) | `c6a9f5b0b7a4` (0.1025.0) | nothing |
| `aether-ui` | [aether-lang-dev/aether-ui](https://github.com/aether-lang-dev/aether-ui) (MIT, and the notices in its README) | `94a0ad0a91bd` | nothing: what the port needed is upstream |

ae3d isn't here: Boids 3D, the one app in three dimensions, projects its own
birds in the shaders it is translated from.

A change made here is a commit of its own after the vendoring one, so that
`git log -- vendor/aether-ui` lists them, each fit to send upstream.
