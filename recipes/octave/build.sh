#!/bin/bash

set -eux

###############################
# CONFIGURE BUILD ENVIRONMENT #
###############################

# set pkg config path to prefix
export PKG_CONFIG_PATH="$PREFIX/lib/pkgconfig"

# Install custom LLVM and flang which includes patch for common symbols
LLVM_DIR="$(pwd)/llvm_dir"
LLVM_PKG="llvm_emscripten-wasm32-20.1.7-h2e33cc4_5.tar.bz2"
mkdir -p $LLVM_DIR
wget --quiet https://github.com/IsabelParedes/llvm-project/releases/download/v20.1.7_emscripten-wasm32/$LLVM_PKG
tar -xf $LLVM_PKG --directory $LLVM_DIR

# Check install
$LLVM_DIR/bin/flang --version
$LLVM_DIR/bin/llvm-nm --version

# Set flags
export EM_LLVM_ROOT=$LLVM_DIR
export FLANG=$LLVM_DIR/bin/flang
export FC=$FLANG
export F77=$FLANG
export F90=$FLANG
export F95=$FLANG
export F18=$FLANG

export FFLAGS="-fPIC --target=wasm32-unknown-emscripten"
export FPICFLAGS="-fPIC"
export FLIBS="-lFortranRuntime"
export FCLIBS="-lFortranRuntime"

export LDFLAGS="-fPIC -L$PREFIX/lib -fwasm-exceptions"
export LD_STATIC_FLAG="-static"
export SH_LDFLAGS="-sSIDE_MODULE=1"
export DL_LDFLAGS="-sSIDE_MODULE=1"
export MKOCTFILE_DL_LDFLAGS="-sSIDE_MODULE=1"

export CFLAGS="-O2 -g0 -fPIC -fwasm-exceptions"
export CXXFLAGS="-g0 -fPIC -fwasm-exceptions"

export EXEEXT=".js"
export OCTAVE_CLI_LTLDFLAGS="-sMAIN_MODULE=1 -sALLOW_MEMORY_GROWTH=1 -L$PREFIX/lib -lFortranRuntime -lFortranDecimal -lpcre2-8 -lblas -llapack -lfreetype"

sed -i 's/-fexceptions/-fwasm-exceptions/g' configure

# This flag is set by some of the configure tests which drag in some of the
# compiler libraries including legacy exceptions. They are not needed.
sed -i 's/postdeps_CXX='"'"'.*'"'"'/postdeps_CXX='\'\''/g' configure

####################
# CONFIGURE OCTAVE #
####################

BUILD="x86_64-unknown-linux-gnu"
HOST="wasm32-unknown-emscripten"

BUILD_DIR="_build"
mkdir -p $BUILD_DIR
cd $BUILD_DIR

# Force autotools to NOT rerun after patches
find . -name "_build*" -prune -o -exec touch -t $(date +%Y%m%d%H%M) {} \;

# SuiteSparse is linked statically (local recipe ../suitesparse). Static
# archives carry no dependency information, so every configure link test
# needs the full chain down to BLAS/LAPACK and the flang runtime.
SS_CONFIG="-lsuitesparseconfig -llapack -lblas -lFortranRuntime -lFortranDecimal"
SS_CHOLMOD="-lcholmod -lamd -lcamd -lcolamd -lccolamd $SS_CONFIG"
# SUNDIALS (local recipe ../sundials, static): IDA with dense and KLU linear
# solvers; same reason for spelling out the whole chain.
SUN_LIBS="-lsundials_ida -lsundials_sunlinsolklu -lsundials_sunlinsoldense -lsundials_sunmatrixsparse -lsundials_sunmatrixdense -lsundials_sunnonlinsolnewton -lsundials_nvecserial -lsundials_core -lklu -lbtf $SS_CHOLMOD"

# ARPACK: Octave's configure probes it by linking a Fortran program with
# $F77 (flang). Cross-compiling, that probe cannot work: flang rejects the
# -fwasm-exceptions in LDFLAGS and cannot link a wasm executable anyway
# (config.log: "flang-20: error: unknown argument: '-fwasm-exceptions'").
# Do the same link check with emcc, the real linker, against the same library
# chain, fail the build if it does not link, and hand configure the result.
# The package test below runs eigs to show it works.
cat > arpack_link_check.c <<'EOF'
#include <stddef.h>
#define P void *
/* dseupd: 22 arguments + 3 hidden CHARACTER lengths (howmny, bmat, which) */
extern void dseupd_(P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P, size_t, size_t, size_t);
int main(void) {
  volatile int never = 0;
  if (never) dseupd_(0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, 1, 1, 1);
  return 0;
}
EOF
$CC $CFLAGS $LDFLAGS -L$PREFIX/lib arpack_link_check.c -o arpack_link_check.js -larpack $SS_CONFIG 2>&1 | tee arpack_link_check.log
test -f arpack_link_check.wasm
if grep -q "signature mismatch: dseupd_" arpack_link_check.log; then echo "dseupd_ signature mismatch"; exit 1; fi
export octave_cv_lib_arpack=yes

# qrupdate (local recipe ../qrupdate, static) for qrupdate, qrinsert,
# qrdelete, qrshift, cholupdate, cholinsert, choldelete, cholshift and
# luupdate. Same probe problem and same remedy as ARPACK; configure also
# links a second Fortran probe for the LU updates (slup1up).
QRUPDATE_LIBS="-lqrupdate $SS_CONFIG"
cat > qrupdate_link_check.c <<'EOF2'
#define P void *
/* sqr1up(m,n,k,Q,ldq,R,ldr,u,v,w) and slup1up(m,n,L,ldl,R,ldr,P,u,v,w) */
extern void sqr1up_(P,P,P,P,P,P,P,P,P,P);
extern void slup1up_(P,P,P,P,P,P,P,P,P,P);
int main(void) {
  volatile int never = 0;
  if (never) { sqr1up_(0,0,0,0,0,0,0,0,0,0); slup1up_(0,0,0,0,0,0,0,0,0,0); }
  return 0;
}
EOF2
$CC $CFLAGS $LDFLAGS -L$PREFIX/lib qrupdate_link_check.c -o qrupdate_link_check.js $QRUPDATE_LIBS 2>&1 | tee qrupdate_link_check.log
test -f qrupdate_link_check.wasm
if grep -q "signature mismatch" qrupdate_link_check.log; then echo "qrupdate signature mismatch"; exit 1; fi
export octave_cv_lib_qrupdate=yes
export octave_cv_func_slup1up=yes

# Override some tests
# (upstream also set ac_octave_suitesparseconfig_pkg_check=no; it is not
# needed here because the --with-* options above give the libraries directly)
export gl_cv_func_setlocale_null_all_mtsafe=no
export gl_cv_func_setlocale_null_one_mtsafe=no
export ac_octave_spqr_check_for_lib=no
export ac_cv_func_pthread_sigmask=no
export ac_cv_header_pthread_h=no
export ac_cv_header_threads_h=no
export ac_cv_type_pthread_t=no
export ac_cv_type_pthread_spinlock_t=no
export gl_cv_const_PTHREAD_CREATE_DETACHED=no
export gl_cv_const_PTHREAD_MUTEX_RECURSIVE=no
export gl_cv_const_PTHREAD_MUTEX_ROBUST=no
export gl_cv_const_PTHREAD_PROCESS_SHARED=no

# Assume putenv is compatible
export gl_cv_func_svid_putenv=yes


# ensure $PREFIX/lib is considered for finding libraries
export LDFLAGS="$LDFLAGS -L$PREFIX/lib"

# link
export LIBS="-lz -lMagick++-6.Q16 -lMagickWand-6.Q16 -lMagickCore-6.Q16 -lbz2 -ltiff -lpng -ljpeg -lxml2"

# delete shared zlib
rm -f $PREFIX/lib/libz.so
rm -f $PREFIX/lib/libz.so.*

emconfigure ../configure \
   --prefix="${PREFIX}" \
   --build="${BUILD}"\
   --host="${HOST}" \
   --srcdir=".." \
   --enable-static \
   --enable-fortran-calling-convention="gfortran" \
   --disable-docs \
   --disable-readline \
   --enable-threads=no \
   --disable-threads \
   --disable-fftw-threads \
   --disable-rpath \
   --with-suitesparseconfig="$SS_CONFIG" \
   --with-amd="-lamd $SS_CONFIG" \
   --with-camd="-lcamd $SS_CONFIG" \
   --with-colamd="-lcolamd $SS_CONFIG" \
   --with-ccolamd="-lccolamd $SS_CONFIG" \
   --with-cholmod="$SS_CHOLMOD" \
   --with-cxsparse="-lcxsparse $SS_CONFIG" \
   --with-umfpack="-lumfpack $SS_CHOLMOD" \
   --with-klu="-lklu -lbtf $SS_CHOLMOD" \
   --with-suitesparseconfig-includedir="$PREFIX/include/suitesparse" \
   --with-amd-includedir="$PREFIX/include/suitesparse" \
   --with-camd-includedir="$PREFIX/include/suitesparse" \
   --with-colamd-includedir="$PREFIX/include/suitesparse" \
   --with-ccolamd-includedir="$PREFIX/include/suitesparse" \
   --with-cholmod-includedir="$PREFIX/include/suitesparse" \
   --with-cxsparse-includedir="$PREFIX/include/suitesparse" \
   --with-umfpack-includedir="$PREFIX/include/suitesparse" \
   --with-klu-includedir="$PREFIX/include/suitesparse" \
   --with-arpack="-larpack $SS_CONFIG" \
   --with-sundials_ida="$SUN_LIBS" \
   --with-sundials_nvecserial="$SUN_LIBS" \
   --with-sundials_sunlinsolklu="$SUN_LIBS" \
   --with-sundials_ida-includedir="$PREFIX/include" \
   --with-sundials_nvecserial-includedir="$PREFIX/include" \
   --with-sundials_sunlinsolklu-includedir="$PREFIX/include" \
   --without-curl \
   --without-spqr \
   --with-fftw3="-lfftw3" \
   --with-fftw3f="-lfftw3f" \
   --with-fftw3-includedir="$PREFIX/include" \
   --with-fftw3f-includedir="$PREFIX/include" \
   --without-glpk \
   --without-glpk \
   --without-hdf5 \
   --without-opengl \
   --without-qhull_r \
   --with-qrupdate="$QRUPDATE_LIBS" \
   --without-z \
   --without-framework-carbon \
   --without-framework-opengl \
   --without-qt \
   --with-magick=Magick++ \
   MAGICK_CFLAGS="$(pkg-config --cflags Magick++)" \
   MAGICK_LIBS="$(pkg-config --libs Magick++)" \
|| { cat config.log; exit 1; }

# Fail early if any SuiteSparse component was silently dropped.
for lib in AMD CAMD COLAMD CCOLAMD CHOLMOD CXSPARSE KLU UMFPACK SUITESPARSECONFIG ARPACK FFTW3 FFTW3F SUNDIALS SUNDIALS_SUNLINSOL_KLU QRUPDATE QRUPDATE_LUU; do
  grep -q "^#define HAVE_${lib} 1" config.h || { echo "configure did not enable ${lib}"; grep -n -i "${lib}" config.log | tail -30; exit 1; }
done


#####################
# BUILD AND INSTALL #
#####################

emmake make --jobs ${CPU_COUNT:-3}

emmake make install

cp src/octave*.wasm $PREFIX/bin/
