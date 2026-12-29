#!/bin/sh
# Writes lib/paints_spirv, the paints' shaders as Vulkan takes them. Run it when
# one of them has changed: until then Vulkan refuses it, and spec_gpu_way fails.
#
#   tools/paints.sh
#
# It needs ae and glslangValidator on the path.
cd "$(dirname "$0")/.." || exit 1
tools/deps.sh || exit 1
mkdir -p build
ae build tools/paints.ae --lib . --lib lib --lib deps/ae3d/src --lib deps/aether-ui \
  --lib deps/ae2d --units=auto -o build/paints >build/paints.log 2>&1 ||
  { cat build/paints.log; exit 1; }
build/paints
