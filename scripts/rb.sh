#!/bin/bash
# Build one recipe with rattler-build for emscripten-wasm32, exactly as
# emscripten-forge CI does (same channels, same variant.yaml), into the local
# channel gitignore/output.  Usage: scripts/rb.sh recipes/<name> [extra args]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G="$ROOT/gitignore"
export PIXI_HOME="$G/pixi-home" PIXI_CACHE_DIR="$G/pixi-cache" RATTLER_CACHE_DIR="$G/rattler-cache"
RB="$G/ef-recipes/.pixi/envs/rattler-build-env/bin/rattler-build"
recipe="$(cd "$1" && pwd)"; shift
mkdir -p "$G/output" "$G/logs"
cd "$G/ef-recipes"
exec "$RB" build \
    --package-format tar-bz2 \
    -c "$G/output" \
    -c https://repo.prefix.dev/emscripten-forge-4x \
    -c microsoft -c conda-forge \
    --target-platform emscripten-wasm32 \
    -m "$G/ef-recipes/variant.yaml" \
    --output-dir "$G/output" \
    --recipe "$recipe" "$@"
