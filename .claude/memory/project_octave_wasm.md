---
name: project-octave-wasm
description: Octave-in-browser with UMFPACK/CHOLMOD spike at /work (own repo, not emt-nla-tutorial); how builds run and the key ABI gotcha
metadata:
  type: project
---
Goal per /work/HANDOFF.md: JupyterLite xeus-octave build with SuiteSparse + visible plots. /work is its own git repo (fresh container); builds in /work/gitignore (pixi, micromamba, rattler-build env under gitignore/ef-recipes/.pixi, local channel gitignore/output). Build a recipe with `scripts/rb.sh recipes/<name>`.

Key gotcha: flang BLAS on wasm32 takes hidden size_t char lengths; missing args become traps, so SuiteSparse needs patch 0001 (generated). Patch the Config/*.h.in template, not the generated header.

**Why:** user asked for own worklog (WORKLOG.md, append-only) and memory in /work/.claude, not ~/.claude; no git worktrees.
**How to apply:** append WORKLOG entries per step, commit after each step.
