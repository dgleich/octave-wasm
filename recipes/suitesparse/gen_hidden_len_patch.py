"""Add Fortran hidden character-length arguments to SuiteSparse's BLAS/LAPACK calls.

Why: on wasm32, a C call whose argument list does not match the callee's
signature is not tolerated the way it is on x86-64. wasm-ld replaces such a
call with a trap (it only prints a "function signature mismatch" warning).
emscripten-forge's reference BLAS/LAPACK is compiled by flang, and flang
appends one hidden `size_t` (an i32 on wasm32) per CHARACTER argument, e.g.
`dgemm_` takes 13 + 2 arguments and `dpotrf_` takes 5 + 1. SuiteSparse's
prototypes in SuiteSparse_config.h omit these lengths, so every call with a
char argument would trap. This is the same class of fix as Octave's
emscripten-forge patch 0009 "Fix Fortran calling convention".

All direct BLAS/LAPACK calls in the SuiteSparse packages we build (AMD, CAMD,
COLAMD, CCOLAMD, CHOLMOD, UMFPACK, KLU, BTF, CXSparse) go through the
SUITESPARSE_BLAS_* / SUITESPARSE_LAPACK_* names declared in
SuiteSparse_config/Config/SuiteSparse_config.h.in, so patching that one header is enough.
(SPQR has its own direct calls; we do not build it.)

Usage: python gen_hidden_len_patch.py SuiteSparse_config/Config/SuiteSparse_config.h.in > patched.h.in
(CMake generates SuiteSparse_config.h from the .h.in template, so patch the template.)
The recipe ships the resulting diff as a patch; this script documents how it
was produced and lets it be regenerated for a new SuiteSparse version.
"""
import re
import sys

src = open(sys.argv[1]).read()

# 1. Prototypes:  <ret> SUITESPARSE_(BLAS|LAPACK)_NAME\n(\n ... \n) NOTHROW ;
proto_re = re.compile(
    r"^(?P<ret>[A-Za-z_][\w ]*?)\s+(?P<name>SUITESPARSE_(?:BLAS|LAPACK)_[A-Z0-9]+)\s*\n"
    r"\((?P<body>.*?)\n\) NOTHROW ;",
    re.S | re.M,
)
nchar = {}


def fix_proto(m):
    body = m.group("body")
    params = re.findall(r"const char \*(\w+)", body)
    nchar[m.group("name")] = len(params)
    if not params:
        return m.group(0)
    extra = ",\n".join(f"    size_t {p}_len" for p in params)
    body = body.rstrip()
    return (f"{m.group('ret')} {m.group('name')}\n({body},\n"
            f"    // hidden Fortran CHARACTER lengths (flang, wasm32)\n{extra}\n) NOTHROW ;")


out = proto_re.sub(fix_proto, src)
assert nchar, "no prototypes found"

# 2. Calls inside the lower-case wrapper macros: SUITESPARSE_BLAS_DGEMM (args) ;
call_re = re.compile(r"\b(SUITESPARSE_(?:BLAS|LAPACK)_[A-Z0-9]+) \(")
pieces, pos, ncalls = [], 0, 0
for m in call_re.finditer(out):
    name = m.group(1)
    if name not in nchar or m.start() < pos:
        continue
    # skip the prototype itself (name followed by newline, not " (")
    depth, i = 1, m.end()
    while depth:
        c = out[i]
        depth += c == "("
        depth -= c == ")"
        i += 1
    close = i - 1
    if nchar[name]:
        pieces.append(out[pos:close])
        pieces.append(", " + ", ".join(["(size_t) 1"] * nchar[name]))
        pos = close
        ncalls += 1
pieces.append(out[pos:])
out = "".join(pieces)

with_char = sum(1 for v in nchar.values() if v)
print(f"prototypes: {len(nchar)} ({with_char} with char args), calls patched: {ncalls}", file=sys.stderr)
assert ncalls == with_char, "every char-taking routine should have exactly one call site"
sys.stdout.write(out)
