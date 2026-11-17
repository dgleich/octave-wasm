#!/bin/bash
# Build the JupyterLite site with our xeus-octave kernel into site/dist.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G="$ROOT/gitignore"
B="$G/site-build"
rm -rf "$B" && mkdir -p "$B"
CHAN="$(cd "${SITE_CHANNEL:-$G/output}" && pwd)"
sed "s#@LOCAL_CHANNEL@#file://$CHAN#" "$ROOT/site/environment.yml.in" > "$B/environment.yml"
cp -r "$ROOT/site/files" "$B/files" 2>/dev/null || true
cd "$B"
PATH="$G/bin:$PATH" MAMBA_ROOT_PREFIX="$G/mamba" \
  "$G/lite/.venv/bin/jupyter" lite build --XeusAddon.empack_config="$ROOT/site/empack_config.yaml" --output-dir "$ROOT/site/dist" 2>&1 | tee "$G/logs/site.log" | tail -5
du -sh "$ROOT/site/dist"
# Our own pages next to the JupyterLite apps.
cp -r "$ROOT/site/embed" "$ROOT/site/dist/embed"
