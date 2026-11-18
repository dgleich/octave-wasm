#!/bin/bash
# Install EigTool where Octave's default path finds it: everything under
# share/octave/site/m is added with genpath (which skips private/, as
# Octave resolves private functions itself).
set -euo pipefail
dest="$PREFIX/share/octave/site/m/eigtool"
mkdir -p "$dest"
cp *.m "$dest/"
cp -r private num_comp "$dest/"
# Matrix Market data for the large sparse demos, which go through MATLAB's
# private arpackc interface and are not ported yet.
rm -f "$dest"/private/*.mtx
