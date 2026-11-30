#!/bin/bash
# Install EigTool where Octave's default path finds it: everything under
# share/octave/site/m is added with genpath (which skips private/, as
# Octave resolves private functions itself).
set -euo pipefail
dest="$PREFIX/share/octave/site/m/eigtool"
mkdir -p "$dest"
cp *.m "$dest/"
# private/ includes the Matrix Market data of the sparse demos.
cp -r private num_comp "$dest/"

# arpackc.oct, a side module like Octave's own .oct files (same flags as
# recipes/octave/build.sh). The ARPACK routines and Octave's API come from
# liboctave and liboctinterp, which the kernel has already loaded.
inc="$PREFIX/include/octave-10.3.0"
$CXX -O2 -g0 -fPIC -fwasm-exceptions -I"$inc/octave" -I"$inc" \
    -c "$RECIPE_DIR/arpackc.cc" -o arpackc.o
$CXX -fPIC -fwasm-exceptions -sSIDE_MODULE=1 arpackc.o -o "$dest/private/arpackc.oct"
