---
name: project-octave-wasm
description: Octave-in-browser with UMFPACK/CHOLMOD at /work (own repo, not emt-nla-tutorial); status, how builds and tests run, key gotchas
metadata:
  type: project
---
Goal per /work/HANDOFF.md. Done 2026-11-17 and reproduced from a fresh clone: SuiteSparse, ARPACK, FFTW, SUNDIALS (IDA+KLU) all work in the browser; Octave patch 0021 fixes Fortran callback signatures (lsode/dassl/daspk/dasrt/quad); tests/emt_probe.m 28/28; Plotly figures with title/dot patches; embed page site/embed; 41 MB gzip per cold load, first result about 4 s. Open: shrink __ode15__.oct (15 MB), print/saveas. README.md has the status, BUILD.md the patch notes, WORKLOG.md (append only) the history.

Build: `scripts/build_all.sh` (from scratch) or `scripts/rb.sh recipes/<x>` + `scripts/build_site.sh`; local channel $BUILD_DIR/output (see BUILD_DIR below). Test: `tests/acceptance.py site/dist shot.png [script.m]`, `tests/embed_check.py`, `tests/compressed_size.py`. Native reference: apt octave 7.3 is installed (`octave-cli`).

Gotchas: flang BLAS on wasm32 takes hidden size_t char lengths (SuiteSparse patch 0001, generated, applied to Config/*.h.in); octave-cli under node crashes on exit, so test printed output; rattler-build needs `==10.3.0` matchspecs; a failed package test moves the package to output/broken; never run two rattler-builds on one cache; emcc does not search $PREFIX/include (give --with-X-includedir); configure's Fortran link probes (ARPACK) cannot work cross-compiling.

David's preferences here: deck check is "at most 1 ulp" (not an absolute tolerance), against the 17-digit exact doubles.

**Why:** user asked for own worklog and memory in /work/.claude, not ~/.claude; no git worktrees.
**How to apply:** append WORKLOG entries per step, commit after each step.

- /work is Dropbox-synced across David's machines. Dropbox renames case-conflicting files (zlib ZLIBConfig/zlibConfig, terminfo, perl pod) to "... (Case Conflict)", which breaks conda package caches. David (2026-11-18): build in /tmp and keep build churn out of Dropbox. Use `export BUILD_DIR=/tmp/octave-wasm` with scripts/rb.sh and build_site.sh (channel, caches, logs, site dist all go there). Tools (pixi env, lite venv, Chromium) stay in gitignore/.
- EigTool port (2026-11-18): recipes/eigtool (BSD-3-Clause, stated in the eigtool.m header; no LICENSE file), 13 patches from branch `octave` of gitignore/psgallery/eigtool-src via git format-patch. The browser crash was Octave bug (convert_position on empty Extent), fixed by octave patch 0022. Gallery page site/gallery; checker tests/gallery_check.py.
- emscripten-forge flang 20.1.7 omits byval/sret on call sites of C complex functions (cabs/csqrt/cexp), so -O2 deletes the argument stores: upstream liblapack build 4 gives complex rcond ~1e-28. recipes/lapack rebuilds it through flang-abi-fix.sh (-O0 IR, add_call_abi_attrs.py, then -O2). Octave's own Fortran is compiled at -O0, so it is unaffected. Any other flang-compiled emscripten-forge package that calls complex libm could have the same bug.
