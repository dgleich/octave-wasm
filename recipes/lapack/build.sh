#!/bin/bash

set -eux

# Compile the Fortran through flang-abi-fix.sh, which adds the byval/sret
# call-site attributes flang omits for C complex arguments (otherwise -O2
# deletes the stores feeding cabs/csqrt/cexp and complex rcond is wrong).
export FLANG_ABI_FIX_REAL="$FC"
export FLANG_ABI_FIX_PYTHON="$BUILD_PREFIX/bin/python"

emcmake cmake -S . -B _build \
    -DCMAKE_BUILD_TYPE=Release \
    -DCBLAS=ON \
    -DLAPACKE=OFF \
    -DBUILD_TESTING=OFF \
    -DCMAKE_Fortran_PREPROCESS=yes \
    -DCMAKE_Fortran_COMPILER="$RECIPE_DIR/flang-abi-fix.sh" \
    -DCMAKE_Fortran_FLAGS="$FFLAGS" \
    -DCMAKE_INSTALL_LIBDIR="lib" \
    -DCMAKE_INSTALL_PREFIX=$PREFIX

$(which cmake) --build _build --parallel "${CPU_COUNT:-4}"
$(which cmake) --install _build
