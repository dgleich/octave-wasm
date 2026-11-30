#!/bin/bash
# Reproduce the whole build from a clean checkout on linux-64:
#   tools -> lapack, suitesparse, fftw, sundials, octave, xeus-octave, eigtool
#   -> JupyterLite site ($BUILD_DIR/dist)
# Tools land in gitignore/ (git-ignored); everything the builds generate
# lands in $BUILD_DIR, default /tmp/octave-wasm (see scripts/rb.sh).
# Usage: scripts/build_all.sh [--skip-packages]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G="$ROOT/gitignore"
W="${BUILD_DIR:-/tmp/octave-wasm}"
mkdir -p "$G/bin" "$W/logs" "$W/output"

# --- tools -----------------------------------------------------------------
if [ ! -x "$G/bin/pixi" ]; then
  curl -sL https://github.com/prefix-dev/pixi/releases/download/v0.84.2/pixi-x86_64-unknown-linux-musl.tar.gz | tar xz -C "$G/bin"
fi
if [ ! -x "$G/bin/micromamba" ]; then
  curl -sL https://micro.mamba.pm/api/micromamba/linux-64/2.10.0 | tar xj -C "$G/bin" --strip-components=1 bin/micromamba
fi
# emscripten-forge recipes checkout: provides pixi.toml (rattler-build 0.67) and
# variant.yaml (emscripten 4.0.9 pins). Pinned to the commit we built against.
UPSTREAM=$(cut -d' ' -f1 "$ROOT/recipes/UPSTREAM_COMMIT")
if [ ! -d "$G/ef-recipes/.git" ]; then
  git clone --filter=blob:none --no-checkout https://github.com/emscripten-forge/recipes.git "$G/ef-recipes"
  git -C "$G/ef-recipes" sparse-checkout set --no-cone /pixi.toml /pixi.lock /variant.yaml
  git -C "$G/ef-recipes" checkout -q "$UPSTREAM"
fi
export PIXI_HOME="$G/pixi-home" PIXI_CACHE_DIR="$W/pixi-cache" RATTLER_CACHE_DIR="${RATTLER_CACHE_DIR:-$W/rattler-cache}"
(cd "$G/ef-recipes" && "$G/bin/pixi" install -e rattler-build-env)

if [ ! -x "$G/lite/.venv/bin/jupyter" ]; then
  mkdir -p "$G/lite"
  uv venv -q "$G/lite/.venv" --python 3.11
  uv pip install -q --python "$G/lite/.venv/bin/python" \
     "jupyterlite-core==0.8.7" "jupyterlite-xeus==6.0.0" "playwright==1.65.2" "plotly==7.1.0"
  PLAYWRIGHT_BROWSERS_PATH="$G/lite/browsers" "$G/lite/.venv/bin/playwright" install chromium
  echo "headless Chromium may need: sudo PLAYWRIGHT_BROWSERS_PATH=$G/lite/browsers $G/lite/.venv/bin/playwright install-deps chromium"
fi

# --- packages --------------------------------------------------------------
if [ "${1:-}" != "--skip-packages" ]; then
  for r in lapack qrupdate suitesparse fftw sundials octave xeus-octave eigtool; do
    echo "== building $r (log: $W/logs/$r.log)"
    "$ROOT/scripts/rb.sh" "$ROOT/recipes/$r" > "$W/logs/$r.log" 2>&1 \
      || { tail -40 "$W/logs/$r.log"; exit 1; }
  done
fi

# --- site ------------------------------------------------------------------
"$ROOT/scripts/build_site.sh"
