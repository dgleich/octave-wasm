#!/bin/bash
# Build one recipe with rattler-build for emscripten-wasm32, exactly as
# emscripten-forge CI does (same channels, same variant.yaml), into the local
# channel gitignore/output (override with RB_OUTPUT=<dir>; that directory is
# also used as the first channel).  Usage: scripts/rb.sh recipes/<name> [args]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G="$ROOT/gitignore"
export PIXI_HOME="$G/pixi-home" PIXI_CACHE_DIR="$G/pixi-cache" RATTLER_CACHE_DIR="$G/rattler-cache"
RB="$G/ef-recipes/.pixi/envs/rattler-build-env/bin/rattler-build"
recipe="$(cd "$1" && pwd)"; shift
OUT="$(mkdir -p "${RB_OUTPUT:-$G/output}" && cd "${RB_OUTPUT:-$G/output}" && pwd)"
mkdir -p "$G/logs"
# A rebuilt package keeps its file name, and when the old file is still there
# rattler-build indexes it with the old size and hash, which micromamba then
# rejects. Remove this recipe's previous packages and the indexes first; the
# build regenerates the indexes from the files.
name=$(grep -m1 -E '^\s+name:' "$recipe/recipe.yaml" | awk '{print $2}')
rm -f "$OUT"/*/"$name"-[0-9]*.tar.bz2 "$OUT"/*/repodata.json
cd "$G/ef-recipes"
exec "$RB" build \
    --package-format tar-bz2 \
    -c "$OUT" \
    -c https://repo.prefix.dev/emscripten-forge-4x \
    -c microsoft -c conda-forge \
    --target-platform emscripten-wasm32 \
    -m "$G/ef-recipes/variant.yaml" \
    --output-dir "$OUT" \
    --recipe "$recipe" "$@"
