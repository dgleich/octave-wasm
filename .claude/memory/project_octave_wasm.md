---
name: project-octave-wasm
description: Octave-in-browser with UMFPACK/CHOLMOD at /work (own repo, not emt-nla-tutorial); status, how builds and tests run, key gotchas
metadata:
  type: project
---
Goal per /work/HANDOFF.md. As of 2026-11-17 the build works: all sparse checks pass in a cold tab; Plotly figures with local title/dot-marker patches; embed page at site/embed; 35 MB gzip per cold load, first result about 4 s from localhost. README.md has the status, BUILD.md the patch notes, WORKLOG.md (append only) the history.

Build: `scripts/build_all.sh` (from scratch) or `scripts/rb.sh recipes/<x>` + `scripts/build_site.sh`; local channel gitignore/output. Test: `tests/acceptance.py site/dist shot.png [script.m]`, `tests/embed_check.py`, `tests/compressed_size.py`. Native reference: apt octave 7.3 is installed (`octave-cli`).

Gotchas: flang BLAS on wasm32 takes hidden size_t char lengths (SuiteSparse patch 0001, generated, applied to Config/*.h.in); octave-cli under node crashes on exit, so test printed output; rattler-build needs `==10.3.0` matchspecs; a failed package test leaves the package unindexed.

David's preferences here: deck check is "at most 1 ulp" (not an absolute tolerance), against the 17-digit exact doubles.

**Why:** user asked for own worklog and memory in /work/.claude, not ~/.claude; no git worktrees.
**How to apply:** append WORKLOG entries per step, commit after each step.
