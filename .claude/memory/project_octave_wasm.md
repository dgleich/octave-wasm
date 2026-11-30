---
name: project-octave-wasm
description: Octave-in-browser with UMFPACK/CHOLMOD at /work (own repo, not emt-nla-tutorial); status, how builds and tests run, key gotchas
metadata:
  type: project
---
Goal per /work/HANDOFF.md. Done 2026-11-17 and reproduced from a fresh clone: SuiteSparse, ARPACK, FFTW, SUNDIALS (IDA+KLU) all work in the browser; Octave patch 0021 fixes Fortran callback signatures (lsode/dassl/daspk/dasrt/quad); tests/emt_probe.m 28/28; Plotly figures with title/dot patches; embed page site/embed; 41 MB gzip per cold load, first result about 4 s. Open: shrink __ode15__.oct (15 MB), print/saveas. README.md has the status, BUILD.md the patch notes, WORKLOG.md (append only) the history.

Build: `scripts/build_all.sh` (from scratch) or `scripts/rb.sh recipes/<x>` + `scripts/build_site.sh`; local channel $BUILD_DIR/output (see BUILD_DIR below). Test: `tests/acceptance.py /tmp/octave-wasm/dist shot.png [script.m]`, `tests/embed_check.py`, `tests/compressed_size.py`. Native reference: apt octave 7.3 is installed (`octave-cli`).

Gotchas: flang BLAS on wasm32 takes hidden size_t char lengths (SuiteSparse patch 0001, generated, applied to Config/*.h.in); octave-cli under node crashes on exit, so test printed output; rattler-build needs `==10.3.0` matchspecs; a failed package test moves the package to output/broken; never run two rattler-builds on one cache; emcc does not search $PREFIX/include (give --with-X-includedir); configure's Fortran link probes (ARPACK) cannot work cross-compiling.

David's preferences here: deck check is "at most 1 ulp" (not an absolute tolerance), against the 17-digit exact doubles.

**Why:** user asked for own worklog and memory in /work/.claude, not ~/.claude; no git worktrees.
**How to apply:** append WORKLOG entries per step, commit after each step.

- /work is Dropbox-synced across David's machines (Dropbox renames case-conflicting files to "... (Case Conflict)", breaking conda caches, and syncs every file of a build env). David (2026-11-18, again 2026-11-30): keep build artifacts in /tmp. Since 2026-11-30 the scripts default BUILD_DIR to /tmp/octave-wasm (channel output/, rattler-cache, pixi-cache, logs, dist/ site, scratch probes). Only tools stay in gitignore/ (bin, ef-recipes pixi env, lite venv + Chromium). This project overrides the global "never use /tmp" rule for build output only.
- The container resets periodically and /tmp/octave-wasm is then gone: if `ls /tmp/octave-wasm/output/emscripten-wasm32` is empty, run `scripts/build_all.sh` (about 1 h; it also reinstalls missing tools). Never keep anything only in /tmp: scripts, test drivers, results and notes go in the repo (tests/, WORKLOG.md) and get committed.
- EigTool port (2026-11-18): recipes/eigtool (BSD-3-Clause, stated in the eigtool.m header; no LICENSE file), 13 patches from branch `octave` of gitignore/psgallery/eigtool-src via git format-patch. The browser crash was Octave bug (convert_position on empty Extent), fixed by octave patch 0022. Gallery page site/gallery; checker tests/gallery_check.py.
- emscripten-forge flang 20.1.7 omits byval/sret on call sites of C complex functions (cabs/csqrt/cexp), so -O2 deletes the argument stores: upstream liblapack build 4 gives complex rcond ~1e-28. recipes/lapack rebuilds it through flang-abi-fix.sh (-O0 IR, add_call_abi_attrs.py, then -O2). Octave's own Fortran is compiled at -O0, so it is unaffected. Any other flang-compiled emscripten-forge package that calls complex libm could have the same bug.
- 2026-11-30: fresh-clone build_all.sh passed all browser checks. EigTool sparse demos: recipes/eigtool/arpackc.cc (+ patches 0014-0018, tests/eigtool_sparse_check.m) match eigs natively and in the browser (after octave 0023-0024). Firefox gives real wasm errors where Chromium only crashes: BROWSER=firefox with PLAYWRIGHT_BROWSERS_PATH=/tmp/octave-wasm/browsers (reinstall after reset). Native mkoctfile needs `sudo apt-get install liboctave-dev` (lost on container reset). EigTool dev branch `octave` lives in gitignore/psgallery/eigtool-src (master = upstream 70c8a3c); regenerate patches with `git format-patch --no-signature master..octave`.
- Next after EigTool (David, 2026-11-30): "get everything else set up for EMT" (scope not yet clarified). qrupdate done (recipes/qrupdate); Octave patches 0023-0024 fixed the browser crash in EigTool sparse demos (queued listeners).
