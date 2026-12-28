#!/bin/sh
# Writes lib/paints_spirv, the paints' shaders as Vulkan takes them. Run it when
# one of them has changed: until then Vulkan refuses it, and spec_gpu_way fails.
#
#   tools/paints.sh ../ae3d
#
# It takes a checkout of ae3d (https://github.com/aether-lang-dev/ae3d), at the
# commit that vendor/README.md names, as the generator there stands on more of
# the engine than is vendored; and glslangValidator and GLFW, which that needs.
cd "$(dirname "$0")/.." || exit 1
[ -d "$1/src/ae3d/quotegen" ] || { sed -n '2,9p' "$0" >&2; exit 2; }
mkdir -p build
ae build tools/paints.ae --lib . --lib lib --lib "$1/src" --lib vendor/aether-ui \
  --lib vendor/ae2d --units=auto -o build/paints >build/paints.log 2>&1 ||
  { cat build/paints.log; exit 1; }
build/paints
