# GNU Octave in the browser with sparse direct solvers

> **TODO (David): your intro goes here.** What this is, why it exists (the EMT lectures), and what you hope people do with it. Everything below the `:::llm` line is tagged as model-written, following [llm-markdown-and-markup](https://github.com/dgleich/llm-markdown-and-markup).

:::llm claude-opus-5-5 2026-11-30 role=assisted

A JupyterLite build of GNU Octave 10.3.0 (xeus-octave kernel, WebAssembly) in which UMFPACK, CHOLMOD, AMD, COLAMD, CCOLAMD, CAMD, KLU, CXSparse, ARPACK, FFTW and SUNDIALS work, the Fortran integrators (`lsode`, `dassl`, `daspk`, `dasrt`, `quad`) no longer crash, and figures from `plot` and `spy` appear inline. It is meant for lecture pages where readers run MATLAB-style code with nothing to install. The original task is in `docs/HANDOFF.md`, the build recipe and patch notes are in `BUILD.md`, and the day-by-day record is in `docs/WORKLOG.md`.

## Try it

The site is at <https://dgleich.github.io/octave-wasm/>. The Octave REPL is at [`repl/index.html?kernel=xoctave`](https://dgleich.github.io/octave-wasm/repl/index.html?kernel=xoctave), JupyterLab with Octave notebooks is at [`lab/`](https://dgleich.github.io/octave-wasm/lab/index.html), the EigTool pseudospectra gallery is at [`gallery/`](https://dgleich.github.io/octave-wasm/gallery/), and a small lecture-style page with a Run button is at [`embed/`](https://dgleich.github.io/octave-wasm/embed/). The first visit downloads about 40 MB (compressed) and the first result appears a few seconds later. Any script in `tests/` can be pasted into the REPL; `tests/emt_probe.m` is a quick tour of what works. The same site is attached to each [release](https://github.com/dgleich/octave-wasm/releases) as `octave-site.zip`, which runs from any static web server, for example `python3 -m http.server` in the unzipped folder.

## Adapting this

There are three levels, and most uses only need the first two.

**Link to the hosted site.** The REPL takes code in its URL, `repl/index.html?kernel=xoctave&code=` followed by the URL-encoded script, so a lecture page can open a ready-to-run example with an ordinary link. `site/embed/index.html` shows the next step: an editable code block with a Run button that opens the REPL in an iframe on the same page. Copy that page and change its code blocks. Because the iframe must come from the same origin as the page, an embedding page has to be served from the same site, which is the reason for the next level.

**Build your own site from the released packages, without compiling anything.** Each release carries the compiled conda packages (Octave, xeus-octave, SuiteSparse, FFTW, SUNDIALS, qrupdate, LAPACK, EigTool) and their `repodata.json`. On linux-64, `scripts/fetch_packages.sh` downloads them into a local channel, and `scripts/build_all.sh --skip-packages` installs the site tools and builds the site from that channel in a few minutes. Put notebooks in `site/files/` and they appear in JupyterLab's file browser; put your own pages next to `site/embed` and `site/gallery` and add them to `scripts/build_site.sh`; add packages from emscripten-forge to `site/environment.yml.in`. The result in `$BUILD_DIR/dist` (default `/tmp/octave-wasm/dist`) is a static site for any host that allows files up to about 35 MB (GitHub Pages does; Cloudflare Pages' 25 MiB limit is too small for `liboctinterp.so`).

**Change Octave or add compiled code.** The recipes in `recipes/` build with rattler-build and the emscripten-forge toolchain; `scripts/rb.sh recipes/NAME` builds one, and `scripts/build_all.sh` builds everything from a clean checkout in about an hour on linux-64. `BUILD.md` explains every patch and recipe change, and `recipes/eigtool/arpackc.cc` is a small example of a compiled Octave extension (`.oct`) for the browser.

## Status against docs/HANDOFF.md

**1. Sparse solvers.** `tests/sparse_plot_checks.m` runs in a cold browser tab with no line reporting FAILED. Sparse `[L,U,P,Q] = lu(A)` and general sparse `A\b` use UMFPACK. SPD sparse `A\b` and `chol` (returning a sparse factor) use CHOLMOD, without the "CHOLMOD unavailable" warning. `amd`, `colamd`, `symamd`, `ccolamd`, `csymamd`, `symbfact` and `etree` all work. Fill matches native desktop Octave 7.3 exactly (`nnz(L+U) = 39535` on the 300×300 test, 20462 on the 900×900 Laplacian). KLU is built and linked, but Octave exposes no `klu` function. ARPACK is in as well, so `eigs` and `svds` work; `eigs(A,4,'sm')` on the 900×900 Laplacian matches native Octave to all ten printed digits.

**Beyond the handoff: what an EMT course needs.** `tests/emt_probe.m` checks 30 one-liners, and all of them match native Octave in the browser, with no warnings. `help` works in the browser through Octave's prebuilt doc cache (patch 0025); `doc` does not. The QR, Cholesky and LU updating functions (`qrupdate`, `cholupdate`, `luupdate`, ...) use qrupdate-ng 1.3.1 (`recipes/qrupdate`), so `decic` and `fminunc` no longer warn that Octave recomputes factorizations. `fft`/`ifft` work through FFTW 3.3.10 (packaged here; emscripten-forge has none). `ode15s`/`ode15i` work through SUNDIALS 7.4 IDA (packaged here), and `ode15s` with a sparse Jacobian goes through SUNDIALS' KLU solver (0.905992, the exact semidiscrete value). `lsode`, `dassl`, `daspk`, `dasrt` and `quad` used to hang the kernel, including in the stock emscripten-forge build, because Octave's C++ callbacks did not match the Fortran call signatures, which WebAssembly enforces; Octave patch 0021 fixes them. `ode45`, `ode23s`, `decic`, sparse `qr` (CXSparse), `ilu`, `ichol`, `bicgstab`, `condest`, `expm`, `fsolve`, `fzero`, `filter`, `conv` and `residue` work as well.

**2. Deck check.** Backslash prints `2.554788631821938 2.549434818702662`. The sparse LU path prints `2.554788631821937 2.549434818702662`, 1 ulp lower in the first component, exactly as native Octave does on x86-64. The script checks both against the exact doubles `[2.5547886318219377; 2.5494348187026623]` with a tolerance of 1 ulp and prints `deck check ok (ulps: backslash 0 0, sparse lu 1 0)`. The 16-digit reference by itself does not pin down a double (it parses to ...9382), which is why the check uses 17 digits.

**3. Figures.** Figures render inline through Plotly (xeus-octave's `plotly` graphics toolkit): `tests/figure_checks.m` draws four figures in one run, including `spy` of a matrix with 4380 nonzeros and `spy(L+U)` with 19562. Two local patches make the figures match Octave: axes titles were dropped and are now drawn, and the `.` marker that `spy` uses for 1000 or more nonzeros is now a small dot rather than a full-size circle. `print` and `saveas` do not work (no OpenGL renderer, Ghostscript or svgconvert in the build). Readers can still save a PNG with the camera button on each figure.

**4. Embedding.** `site/embed/index.html` is a small lecture-style page. An editable code block with a Run button opens the JupyterLite REPL in a same-origin iframe with the code preloaded. The page reports the time to the first result and scrolls the output to the top. Measured from localhost in a cold headless Chromium (`tests/acceptance.py`, `tests/embed_check.py`):

| | |
|---|---|
| first result, REPL page | about 4 s after page load |
| first result, embed page | 4 to 10 s after page load, including the Run click and iframe start |
| download per cold load | 119 MB raw; 41 MB gzip; 32 MB brotli (what a compressing static host would send); 15 MB raw of it is the SUNDIALS module `__ode15__.oct`, which still links its own copies of its dependencies |
| site on disk | about 175 MB |

The stock emscripten-forge site fetched 182.5 MB raw in a cold load and had no sparse solvers. The savings come from an empack filter that drops static libraries, dead `.oct` modules and duplicate copies of the shared libraries, and from removing Python and plotly-python from the kernel environment.

**5. Reproducible.** `scripts/build_all.sh` builds everything from a clean checkout: tools, then SuiteSparse, FFTW, SUNDIALS, Octave and xeus-octave with rattler-build and the emscripten-forge toolchain, then the site. It was run from a fresh clone with nothing reused, and the resulting site passed every browser check above. The output is reproducible in function, not bit-for-bit: the shared libraries embed the absolute build directory path. `BUILD.md` explains every change to the upstream recipes and every patch.

**6. Pseudospectra gallery.** `site/gallery/index.html` runs the eight examples from the front page of Embree and Trefethen's Pseudospectra Gateway, with the Gateway's code unchanged, on EigTool 2.4.1 ported to GNU Octave (`recipes/eigtool`, 18 patches). Each draws its figure in 12 to 21 s in a cold tab (`tests/gallery_check.py`), with no errors or warnings, and the pictures match native Octave. Getting there took two fixes beyond EigTool: an Octave heap overrun in `convert_position` (octave patch 0022), and a rebuilt LAPACK (`recipes/lapack`), because emscripten-forge's flang miscompiles calls to the C complex functions at -O2, making complex `rcond` about 1e-28. `build_all.sh` (which now also builds lapack and eigtool) was rerun from a fresh clone of commit 8cd05b8 on 2026-11-30 and every browser check above passed. EigTool's ten sparse demos also run in the browser (`tests/eigtool_sparse_check.m`, 10 to 18 s each): ARPACK goes through our `arpackc.oct`, and the eigenvalue estimates EigTool plots equal Octave's `eigs` (to 1.3e-14). They needed Octave patches 0023-0024: emscripten-forge's build queued every graphics listener, and running one after its object was deleted corrupted the kernel's heap. Builds write to `$BUILD_DIR`, default `/tmp/octave-wasm`, outside the checkout.

## Layout

    recipes/lapack/         upstream LAPACK recipe built through flang-abi-fix.sh (complex call fix)
    recipes/suitesparse/    new recipe; patch 0001 generated by gen_hidden_len_patch.py
    recipes/qrupdate/       new recipe (qrupdate-ng 1.3.1, static; for qrupdate/cholupdate/luupdate)
    recipes/fftw/           new recipe (FFTW 3.3.10, double + single)
    recipes/sundials/       new recipe (SUNDIALS 7.4 IDA + KLU)
    recipes/octave/         upstream recipe + SuiteSparse/ARPACK/FFTW/SUNDIALS/qrupdate options, patches 0020-0025, package tests
    recipes/xeus-octave/    upstream recipe + plotly-toolkit patches 0001-0005 (titles, dot markers, patches, visibility, redraws)
    recipes/eigtool/        EigTool 2.4.1 for Octave, 18 patches, arpackc.cc (ARPACK for the sparse demos)
    site/                   environment template, empack filter, embed demo page, gallery page
    scripts/                build_all.sh, build_site.sh, rb.sh (one recipe), fetch_packages.sh (released packages)
    docs/                   HANDOFF.md (the original task), WORKLOG.md (append-only history)
    .github/workflows/      pages.yml: deploys a release's octave-site.zip to GitHub Pages
    tests/                  acceptance and figure scripts, browser drivers, size tool
    gitignore/              tools: pixi, rattler-build env, site venv, Chromium (git-ignored)
