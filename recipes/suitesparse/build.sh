#!/bin/bash
# Static, position-independent SuiteSparse archives for emscripten-wasm32.
# They are linked into Octave's liboctave.so side module, the same way the
# Octave recipe consumes libblas.a/liblapack.a.
set -eux

export CFLAGS="${CFLAGS:-} -O2 -g0 -fPIC -fwasm-exceptions"
export CXXFLAGS="${CXXFLAGS:-} -O2 -g0 -fPIC -fwasm-exceptions"
export LDFLAGS="${LDFLAGS:-} -fPIC -fwasm-exceptions"

# Reference BLAS/LAPACK from emscripten-forge (static, compiled by flang:
# 32-bit integers, void returns, hidden size_t char lengths -> patch 0001).
BLAS_LIBS="$PREFIX/lib/libblas.a"
LAPACK_LIBS="$PREFIX/lib/liblapack.a;$PREFIX/lib/libblas.a"

emcmake cmake -S . -B _build \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=$PREFIX \
    -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
    -DSUITESPARSE_ENABLE_PROJECTS="suitesparse_config;amd;btf;camd;ccolamd;colamd;cholmod;cxsparse;klu;umfpack" \
    -DBUILD_SHARED_LIBS=OFF \
    -DBUILD_STATIC_LIBS=ON \
    -DBUILD_TESTING=OFF \
    -DSUITESPARSE_DEMOS=OFF \
    -DSUITESPARSE_USE_OPENMP=OFF \
    -DSUITESPARSE_USE_CUDA=OFF \
    -DSUITESPARSE_USE_FORTRAN=OFF \
    -DSUITESPARSE_USE_PYTHON=OFF \
    -DSUITESPARSE_USE_64BIT_BLAS=OFF \
    -DSUITESPARSE_USE_STRICT=ON \
    -DSUITESPARSE_C_TO_FORTRAN="(name,NAME) name##_" \
    -DCHOLMOD_PARTITION=OFF \
    -DBLA_VENDOR=Generic \
    -DBLAS_LIBRARIES="$BLAS_LIBS" \
    -DLAPACK_LIBRARIES="$LAPACK_LIBS"

$(which cmake) --build _build -j${CPU_COUNT:-4}
$(which cmake) --install _build

# Refuse to package a build whose BLAS prototypes lost the hidden lengths.
grep -q "hidden Fortran CHARACTER lengths" $PREFIX/include/suitesparse/SuiteSparse_config.h
