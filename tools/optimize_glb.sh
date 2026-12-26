#!/usr/bin/env bash
# Optimize a .gltf or .glb model for Godot 4.8 Android gl_compatibility (mobile 60fps).
# Usage: ./tools/optimize_glb.sh input.gltf output.glb [max_tex_size=1024]
set -euo pipefail

if [ $# -lt 2 ]; then
  echo "Usage: $0 <input.gltf|glb> <output.glb> [max_tex_size=1024]"
  exit 1
fi

INPUT="$1"
OUTPUT="$2"
MAX_TEX="${3:-1024}"

mkdir -p "$(dirname "$OUTPUT")"

echo "[1/2] Running gltf-transform optimize (dedup, prune, resize<=${MAX_TEX})..."
gltf-transform optimize "$INPUT" "$OUTPUT" \
  --compress false \
  --texture-compress false \
  --texture-size "$MAX_TEX"

echo "[2/2] Inspecting output model:"
gltf-transform inspect "$OUTPUT" | head -n 35
ls -lh "$OUTPUT"
