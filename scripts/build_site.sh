#!/bin/bash
# Build the JupyterLite site with our xeus-octave kernel into $BUILD_DIR/dist
# (default /tmp/octave-wasm/dist; see scripts/rb.sh).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G="$ROOT/gitignore"
W="${BUILD_DIR:-/tmp/octave-wasm}"
DIST="$W/dist"
mkdir -p "$W/logs"
B="$W/site-build"
rm -rf "$B" && mkdir -p "$B"
CHAN="$(cd "${SITE_CHANNEL:-$W/output}" && pwd)"
sed "s#@LOCAL_CHANNEL@#file://$CHAN#" "$ROOT/site/environment.yml.in" > "$B/environment.yml"
cp -r "$ROOT/site/files" "$B/files" 2>/dev/null || true
cd "$B"
PATH="$G/bin:$PATH" MAMBA_ROOT_PREFIX="$W/mamba" \
  "$G/lite/.venv/bin/jupyter" lite build --XeusAddon.empack_config="$ROOT/site/empack_config.yaml" --output-dir "$DIST" 2>&1 | tee "$W/logs/site.log" | tail -5
du -sh "$DIST"
# Our own pages next to the JupyterLite apps.
cp -r "$ROOT/site/embed" "$DIST/embed"
cp -r "$ROOT/site/gallery" "$DIST/gallery"
cp -r "$ROOT/site/emt" "$DIST/emt"
