#!/bin/bash
# Build one recipe with rattler-build for emscripten-wasm32, exactly as
# emscripten-forge CI does (same channels, same variant.yaml), into the local
# channel $BUILD_DIR/output (override with RB_OUTPUT=<dir>; that directory is
# also used as the first channel).  Usage: scripts/rb.sh recipes/<name> [args]
# BUILD_DIR (default /tmp/octave-wasm, outside the Dropbox-synced checkout)
# holds everything builds generate: the channel, rattler-build's work
# directories, the package caches and logs. It does not survive a container
# reset; scripts/build_all.sh regenerates it.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G="$ROOT/gitignore"
W="${BUILD_DIR:-/tmp/octave-wasm}"
export PIXI_HOME="$G/pixi-home" PIXI_CACHE_DIR="$W/pixi-cache" RATTLER_CACHE_DIR="${RATTLER_CACHE_DIR:-$W/rattler-cache}"
RB="$G/ef-recipes/.pixi/envs/rattler-build-env/bin/rattler-build"
recipe="$(cd "$1" && pwd)"; shift
OUT="$(mkdir -p "${RB_OUTPUT:-$W/output}" && cd "${RB_OUTPUT:-$W/output}" && pwd)"
# A rebuilt package keeps its file name, and when the old file is still there
# rattler-build indexes it with the old size and hash, which micromamba then
# rejects. Remove this recipe's previous packages and the indexes first; the
# build regenerates the indexes from the files.
# Every patch file must be applied: fail if recipe.yaml does not list one.
for f in "$recipe"/patches/*.patch; do
  [ -e "$f" ] || continue
  grep -qF "patches/$(basename "$f")" "$recipe/recipe.yaml" \
    || { echo "rb.sh: $f is not listed in $recipe/recipe.yaml" >&2; exit 1; }
done
# A multi-output recipe (lapack: libblas, libcblas, liblapack) names each
# package; every literal name: in recipe.yaml is a package or the context name.
for name in $(grep -E '^\s+name:' "$recipe/recipe.yaml" | awk '{print $2}' | grep -v '\$'); do
  rm -f "$OUT"/*/"$name"-[0-9]*.tar.bz2
done
rm -f "$OUT"/*/repodata.json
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
