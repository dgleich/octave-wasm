# Handoff: Octave in the browser with UMFPACK and plotting

## The goal

We are building online lecture modules on the numerical linear algebra inside electromagnetic transient (EMT) simulation (repo `/work/emt-nla-tutorial`, Goal 1 in `docs/goal.md`). Readers should be able to run MATLAB-style code inline on the lecture page, with nothing to install, and the same code should run unchanged in real MATLAB or Octave on their own machine. That needs a browser build of GNU Octave in which sparse direct solvers and plotting work. Sparse solvers are the subject of the course (sparse LU, Cholesky, orderings, backslash on sparse matrices), so a build without them is not useful to us.

Your job is to produce that build and prove it works. Nothing about the lecture pages themselves is needed yet.

## Done means

All of the following hold in a cold browser tab served from a static web server (no application server):

1. `spikes/octave-inline/sparse_plot_checks.m` runs with no line reporting FAILED. In particular these work on sparse matrices: `[L,U,P,Q] = lu(A)` (UMFPACK), `A\b` for a general sparse A (UMFPACK), `A\b` for a sparse SPD A (CHOLMOD), `chol(S)` returning a sparse factor (CHOLMOD), and `amd`, `colamd`, `symamd`. KLU is welcome but optional.
2. The deck check in that script prints `2.554788631821938 2.549434818702662`, both for backslash and for the sparse LU path.
3. `plot` and `spy` produce a figure the reader can see on the page. Verify this with a screenshot that shows the figure, not just a missing error. Several figures in one run should work, and `print`/`saveas` to PNG or SVG is a bonus.
4. The build can be embedded in our own page: either the JupyterLite REPL in an iframe, or a small custom page that loads the kernel in a web worker. Record the download size and the time from page load to the first result.
5. The build is reproducible from a recipe or script committed to the repo, with notes on every patch.

## What we already know (17 November 2026)

**JupyterLite xeus-octave.** Octave 10.3.0 from emscripten-forge, package `xeus-octave` 0.7.0 on channel `https://repo.prefix.dev/emscripten-forge-4x`. We built it with `jupyterlite-core` 0.8.7 and `jupyterlite-xeus` 6.0.0, and micromamba must be on PATH for the build. It works, and the kernel banner appears about 6 s after a cold load from localhost. The site is 238 MB on disk, of which the Octave packages are about 78 MB and the shared libraries about 53 MB. It has no SuiteSparse. Sparse `lu` and sparse backslash fail with "support for UMFPACK was unavailable or disabled when liboctave was built", and SPD backslash first warns that CHOLMOD is unavailable. A grep of `liboctave.so` and `liboctinterp.so` finds no `umfpack_`, `cholmod_`, `klu_` or `amd_order` symbols. The environment also pulls in a `plotly` package, which suggests the kernel renders figures through Plotly, but we never got as far as testing plots there. One more detail: in the JupyterLite REPL, an uncaught error in one cell stops every cell queued after it, so put checks in one cell wrapped in try/catch.

**Edge Tools playground** (https://app.edgetools.io/octave). This runs Octave 11.3.0 in WebAssembly and fetches only about 10 MB from `cdn.edgetools.io` (`octave.mjs`, a 3.3 MB `octave.wasm`, and a 7 MB `octave-runtime.tar`). The whole check ran in 3.3 s including the download. It also lacks SuiteSparse (UMFPACK, CHOLMOD and AMD all missing). `pcg`, `gmres` and `symrcm` work. Its graphics toolkit is `webgl`, and `plot`/`spy` run without error, but the figure did not appear in a headless full-page screenshot, so rendering is unconfirmed. It is a closed third-party app, useful only as evidence that a lean Octave build of about 10 MB with a WebGL plot path is possible.

**emscripten-forge packages.** `openblas` 0.3.34, `arpack` 3.9.1 and `glpk` 5.0.0 exist for `emscripten-wasm32`. There is no `suitesparse`, `libsuitesparse`, `umfpack` or `cholmod` package, and no `qrupdate` or `fftw` either.

**How Octave was built for WebAssembly.** The Jupyter blog post on this (https://blog.jupyter.org/posts/2025/gnu-octave-meets-jupyterlite-compute-anywhere-anytime/) says GUI features were disabled and the Fortran calling conventions consolidated, using a toolchain that combines LLVM Flang and Emscripten. The recipe should be in the emscripten-forge recipes repository (https://github.com/emscripten-forge/recipes, look for `octave` and `xeus-octave` under the emscripten recipes). Start by reading that recipe and its patches.

## Suggested path

Package SuiteSparse for emscripten-forge, then rebuild Octave against it. SuiteSparse 7.x builds with CMake, and the parts we need (SuiteSparse_config, AMD, CAMD, COLAMD, CCOLAMD, CHOLMOD, UMFPACK, optionally KLU, BTF and CXSparse) are plain C on top of BLAS and LAPACK. Turn off CUDA, OpenMP and the Fortran parts, link against emscripten-forge's OpenBLAS, and build static or side-module libraries in the same way the Octave recipe consumes OpenBLAS. Watch the BLAS integer size: SuiteSparse can use 32- or 64-bit BLAS integers, and it has to match the OpenBLAS build and Octave's own configuration. Then add SuiteSparse as a host dependency of the Octave recipe and make sure configure finds it. Octave's configure has per-library options of the form `--with-umfpack`, `--with-cholmod`, `--with-amd` and so on, with matching include and lib directory options. Check the exact names in Octave 10's `configure --help`, and read `config.log` to confirm each one was found rather than silently skipped. Afterwards, grep the built libraries for `umfpack_dl_numeric` or `umfpack_di_numeric` and `cholmod_l_analyze`, which were absent before.

For plotting, first check what the xeus-octave kernel does with figures in JupyterLite (the `plotly` dependency is the lead). Then decide whether that path shows figures inline in the REPL. If it does not, look at how Edge Tools' `webgl` toolkit works, or fall back to rendering figures through `print` to SVG and displaying the file. Whatever works has to show `spy` of a sparse matrix, since we use that constantly.

If packaging for emscripten-forge turns out to be the wrong route, building Octave and SuiteSparse directly with Emscripten outside conda is acceptable, as long as the result is reproducible from a script in the repo. Report back before spending a long time on any one route.

## Tools already in place on this machine

Everything lives under `/work/emt-nla-tutorial` on the branch `spike/octave-inline`. Downloads and builds go in `gitignore/` (git-ignored and visible). Do not use `/tmp`. `gitignore/octave-spike/` has a Python venv (`.venv`) with `jupyterlite-core`, `jupyterlite-xeus` and `playwright`, a micromamba binary in `bin/`, Playwright's Chromium in `browsers/` (set `PLAYWRIGHT_BROWSERS_PATH` to that folder), and the stock xeus-octave site built in `dist/`. Rebuild with `PATH=$PWD/bin:$PATH MAMBA_ROOT_PREFIX=$PWD/mamba .venv/bin/jupyter lite build --output-dir dist`, and serve with `python3 -m http.server 8765 --bind 127.0.0.1` from `dist/`.

Three scripts in `spikes/octave-inline/` help with testing. `drive_repl.py URL_FILE SCREENSHOT [TIMEOUT]` loads a JupyterLite REPL URL whose `code=` parameters are cells (`repl/index.html?kernel=xoctave&code=...`), waits for a cell to print "elapsed", and dumps each output area's text with counts of images, SVG and Plotly nodes. `drive_edgetools.py` does the same for the Edge Tools playground, and `probe_page.py` lists a page's network requests. `sparse_plot_checks.m` is the acceptance script. It prints `DONE-MARKER` at the end, which `drive_edgetools.py` waits for. For `drive_repl.py`, put the whole script in one cell and print "elapsed" at the end.

## Working conventions in this repo

Keep `WORKLOG.md` up to date. It is append only, and a pre-commit hook rejects edits to earlier lines, so add a dated entry at the bottom for each step. Commit after every meaningful step. End commit messages with the Co-Authored-By line used in the existing history. Do not write anything about this project into `~/.claude`. Agent memory for this workspace lives in `/work/.claude/`. Do not suppress warnings or errors to make a check pass; fix the cause.

## Licensing note

Octave is GPL v3, and UMFPACK and parts of CHOLMOD are GPL as well. Serving a GPL WebAssembly build from a public page is fine as long as we also point to the corresponding source and our build recipe. Keep the recipe and patches public in the repo for that reason.
