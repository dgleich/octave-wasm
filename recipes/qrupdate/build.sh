#!/bin/bash
set -eux
# Fortran goes through recipes/lapack's flang-abi-fix.sh, which restores the
# byval/sret call-site attributes emscripten-forge's flang omits for C complex
# arguments (see BUILD.md, recipes/lapack).
export FLANG_ABI_FIX_REAL="$FC"
export FLANG_ABI_FIX_PYTHON="$BUILD_PREFIX/bin/python"
# Static archive with -fPIC, linked into liboctave. flang cannot link wasm
# executables, so CMake's compiler check (which links one) is skipped, and the
# example and test programs (patch 0001) and the C interface (whose
# FortranCInterface check links one too) are left out; Octave calls the
# Fortran routines directly. ($(which cmake): the emscripten activation wraps
# a plain "cmake" in emcmake, which breaks --build and --install.)
emcmake cmake -S . -B _build -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_SHARED_LIBS=OFF -DBUILD_STATIC_LIBS=ON -DQRUPDATE_STATIC_WITH_PIC=ON \
    -DQRUPDATE_C_INTERFACE=OFF -DQRUPDATE_DOCS=OFF -DQRUPDATE_EXAMPLES_AND_TESTS=OFF \
    -DCMAKE_Fortran_COMPILER="$RECIPE_DIR/../lapack/flang-abi-fix.sh" \
    -DCMAKE_Fortran_FLAGS="$FFLAGS" -DCMAKE_Fortran_COMPILER_WORKS=ON \
    -DBLAS_LIBRARIES="$PREFIX/lib/libblas.a" -DLAPACK_LIBRARIES="$PREFIX/lib/liblapack.a" \
    -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_INSTALL_PREFIX="$PREFIX"
$(which cmake) --build _build --parallel "${CPU_COUNT:-4}"
$(which cmake) --install _build
