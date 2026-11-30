#!/bin/bash
# Download the compiled packages attached to a GitHub release of this repo
# into the local channel that scripts/build_site.sh reads ($BUILD_DIR/output,
# default /tmp/octave-wasm/output), so the site can be built without
# compiling anything:
#   scripts/fetch_packages.sh [TAG]          (default: the latest release)
#   scripts/build_all.sh --skip-packages
set -euo pipefail
REPO="${REPO:-dgleich/octave-wasm}"
W="${BUILD_DIR:-/tmp/octave-wasm}"
CHAN="$W/output"
TAG="${1:-}"
if [ -n "$TAG" ]; then API="https://api.github.com/repos/$REPO/releases/tags/$TAG"
else API="https://api.github.com/repos/$REPO/releases/latest"; fi
mkdir -p "$CHAN/emscripten-wasm32" "$CHAN/noarch"
urls=$(curl -fsSL "$API" | python3 -c '
import json, sys
for a in json.load(sys.stdin)["assets"]:
    if a["name"].endswith(".tar.bz2") or a["name"] == "repodata.json":
        print(a["browser_download_url"])')
[ -n "$urls" ] || { echo "no packages found in $API" >&2; exit 1; }
for u in $urls; do
  echo "fetching $(basename "$u")"
  curl -fsSL -o "$CHAN/emscripten-wasm32/$(basename "$u")" "$u"
done
# Conda channels need a noarch subdirectory, even an empty one.
[ -f "$CHAN/noarch/repodata.json" ] || \
  echo '{"info":{"subdir":"noarch"},"packages":{},"packages.conda":{},"repodata_version":1}' > "$CHAN/noarch/repodata.json"
echo "local channel ready: $CHAN"
