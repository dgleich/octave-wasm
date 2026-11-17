#!/bin/bash
# Static, position-independent FFTW 3 for emscripten-wasm32, in double
# (libfftw3) and single (libfftw3f) precision; Octave needs both for fft.
# Built with FFTW's CMake build (its autotools config.sub predates
# emscripten). No threads, no OpenMP, no SIMD codelets (FFTW has no wasm SIMD
# backend). CMAKE_POLICY_VERSION_MINIMUM: FFTW's CMakeLists.txt asks for
# cmake 2.8, which CMake 4 refuses.
set -eux

export CFLAGS="${CFLAGS:-} -O3 -g0 -fPIC -fwasm-exceptions"

for float in OFF ON; do
  emcmake cmake -S . -B _build_float_$float \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
      -DCMAKE_INSTALL_PREFIX=$PREFIX \
      -DCMAKE_INSTALL_LIBDIR=lib \
      -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
      -DBUILD_SHARED_LIBS=OFF \
      -DBUILD_TESTS=OFF \
      -DENABLE_FLOAT=$float \
      -DENABLE_THREADS=OFF \
      -DENABLE_OPENMP=OFF \
      -DDISABLE_FORTRAN=ON
  $(which cmake) --build _build_float_$float -j${CPU_COUNT:-4}
  $(which cmake) --install _build_float_$float
done
