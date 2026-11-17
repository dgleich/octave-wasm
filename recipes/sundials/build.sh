#!/bin/bash
# Static, position-independent SUNDIALS for emscripten-wasm32: only IDA (what
# Octave's ode15s/ode15i use) plus its serial vector, dense and KLU linear
# solvers. Double precision and 32-bit sunindextype, matching Octave's 32-bit
# octave_idx_type on wasm32 and the int32 KLU interface (klu_*) of our
# SuiteSparse. KLU is found through SuiteSparse's installed CMake config.
set -eux

export CFLAGS="${CFLAGS:-} -O2 -g0 -fPIC -fwasm-exceptions"
export CXXFLAGS="${CXXFLAGS:-} -O2 -g0 -fPIC -fwasm-exceptions"

emcmake cmake -S . -B _build \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=$PREFIX \
    -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_PREFIX_PATH=$PREFIX \
    -DCMAKE_FIND_ROOT_PATH=$PREFIX \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DBUILD_SHARED_LIBS=OFF \
    -DBUILD_STATIC_LIBS=ON \
    -DBUILD_ARKODE=OFF -DBUILD_CVODE=OFF -DBUILD_CVODES=OFF \
    -DBUILD_IDA=ON -DBUILD_IDAS=OFF -DBUILD_KINSOL=OFF \
    -DBUILD_FORTRAN_MODULE_INTERFACE=OFF \
    -DSUNDIALS_PRECISION=DOUBLE \
    -DSUNDIALS_INDEX_SIZE=32 \
    -DENABLE_KLU=ON \
    -DENABLE_LAPACK=OFF \
    -DENABLE_MPI=OFF -DENABLE_OPENMP=OFF -DENABLE_PTHREAD=OFF \
    -DEXAMPLES_ENABLE_C=OFF -DEXAMPLES_ENABLE_CXX=OFF -DEXAMPLES_INSTALL=OFF \
    -DSUNDIALS_TEST_ENABLE_UNIT_TESTS=OFF \
    -DSUNDIALS_ENABLE_ERROR_CHECKS=OFF

$(which cmake) --build _build -j${CPU_COUNT:-4}
$(which cmake) --install _build
