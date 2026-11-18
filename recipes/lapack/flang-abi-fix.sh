#!/bin/bash
# Fortran compiler wrapper around emscripten-forge's flang 20 for wasm32.
#
# That flang declares C complex arguments and results with byval/sret
# (`declare double @cabs(ptr byval({double,double}) align 4)`) but calls
# without them (`call double @cabs(ptr %t)`). At -O2 and above LLVM then
# deletes the stores that fill %t, because it knows cabs/csqrt/cexp read
# no memory through a plain pointer: LAPACK's complex rcond, dzsum1 and
# izmax1, among others, come out wrong.
#
# For each compile (-c ... -o OBJ) this wrapper emits unoptimized LLVM IR,
# copies the declared byval/sret attributes onto the call sites
# (add_call_abi_attrs.py), and then optimizes and compiles that IR at the
# requested -O level. Every other invocation is passed through unchanged.
#
# Environment: FLANG_ABI_FIX_REAL is the real flang; FLANG_ABI_FIX_PYTHON
# the Python to run the fixer with (default python3).
set -euo pipefail
real="${FLANG_ABI_FIX_REAL:?set FLANG_ABI_FIX_REAL to the real flang}"
python="${FLANG_ABI_FIX_PYTHON:-python3}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

compile=0 out="" opt="-O0" expect_out=0
front=() back=() srcs=()
for a in "$@"; do
  if [ $expect_out = 1 ]; then out="$a"; expect_out=0; continue; fi
  case "$a" in
    -c) compile=1; continue ;;
    -o) expect_out=1; continue ;;
    -O*) opt="$a"; continue ;;
    -S|-E|-emit-llvm|-M|-MM|-fsyntax-only) exec "$real" "$@" ;;
  esac
  front+=("$a")
  case "$a" in
    -*) ;;
    *.f|*.F|*.for|*.FOR|*.f90|*.F90|*.f95|*.F95|*.f03|*.F03|*.f08|*.F08|*.i) srcs+=("$a") ;;
  esac
  # Code generation options also apply to the second (IR -> object) step.
  case "$a" in
    --target=*|-fPIC|-fpic|-m*) back+=("$a") ;;
  esac
done
if [ $compile = 0 ]; then exec "$real" "$@"; fi
[ ${#srcs[@]} = 1 ] || { echo "flang-abi-fix.sh: need exactly one Fortran source with -c: $*" >&2; exit 1; }
# Without -o the object is named after the source, in the current directory
# (autoconf's conftest compiles).
if [ -z "$out" ]; then out="$(basename "${srcs[0]%.*}").o"; fi

ll="$out.abi.ll"
"$real" "${front[@]}" -O0 -S -emit-llvm -o "$ll"
"$python" "$here/add_call_abi_attrs.py" "$ll"
"$real" "${back[@]}" "$opt" -c "$ll" -o "$out"
rm -f "$ll"
