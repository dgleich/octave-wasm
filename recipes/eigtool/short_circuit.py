#!/usr/bin/env python3
"""Rewrite MATLAB-style short-circuit conditions as || and &&.

In an if/elseif/while condition MATLAB lets the elementwise | and & short-
circuit, and EigTool relies on that in guards such as
    if isfield(opts,'x') & opts.x==1,
GNU Octave does the same but warns "Matlab-style short-circuit operation
performed".  The portable spelling is || and &&, which mean the same in
MATLAB whenever the operands are scalars.

Usage: short_circuit.py ROOT LOG...
  LOG files hold Octave output; every "short-circuit" warning names the
  function and line that triggered it.  Only those statements are rewritten,
  after which the operands are known to have been scalar there.  Only the
  condition is touched (up to the first top-level comma, semicolon or end
  of statement), and string literals are skipped.
"""
import os
import re
import sys


def find_file(root, func):
    base = func.split(">")[0]          # subfunction "f>g" lives in f.m
    for d in ("", "private", "num_comp"):
        p = os.path.join(root, d, base + ".m")
        if os.path.exists(p):
            return p
    raise SystemExit(f"no file for {func}")


def locations(logs):
    locs = set()
    for log in logs:
        lines = open(log, errors="replace").read().splitlines()
        for i, l in enumerate(lines):
            if "Matlab-style short-circuit" in l:
                m = re.match(r"\s*(\S+) at line (\d+) column", lines[i + 2])
                if m:
                    locs.add((m.group(1), int(m.group(2))))
    return locs


def rewrite_condition(text):
    """Rewrite | and & in the condition at the start of TEXT (an if/while
    statement possibly spanning '...' continuations). Returns new text."""
    out, i, depth, quote_ok = [], 0, 0, False
    m = re.match(r"\s*(if|elseif|while)\b", text)
    if not m:
        raise ValueError("not a condition: " + text[:60])
    out.append(text[: m.end()])
    i = m.end()
    while i < len(text):
        c = text[i]
        if c == "'" and not quote_ok:       # string literal
            j = i + 1
            while j < len(text):
                if text[j] == "'" and text[j + 1 : j + 2] == "'":
                    j += 2
                    continue
                if text[j] == "'":
                    break
                j += 1
            out.append(text[i : j + 1])
            i = j + 1
            quote_ok = True
            continue
        if text.startswith("...", i):         # continuation: copy to end of line
            j = text.index("\n", i)
            out.append(text[i : j + 1])
            i = j + 1
            quote_ok = False
            continue
        if c == "%":
            break
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif depth == 0 and c in ",;\n":
            break
        if c in "|&":
            if text[i + 1 : i + 2] == c:      # already || or &&
                out.append(c + c)
                i += 2
                quote_ok = False
                continue
            out.append(c + c)
            i += 1
            quote_ok = False
            continue
        out.append(c)
        # a quote right after these is a transpose, not a string
        quote_ok = c.isalnum() or c in "_)]}.'"
        i += 1
    out.append(text[i:])
    return "".join(out)


def continued(line):
    return re.search(r"\.\.\.[^']*$", line) is not None and \
        re.search(r"\.\.\.\s*(%.*)?$", line) is not None


def main():
    root, logs = sys.argv[1], sys.argv[2:]
    byfile = {}
    for func, line in locations(logs):
        byfile.setdefault(find_file(root, func), set()).add(line)
    for path, lines in sorted(byfile.items()):
        src = open(path, newline="").read().split("\n")
        starts = set()
        for ln in lines:                      # walk back over continuations
            k = ln - 1
            while k > 0 and continued(src[k - 1]):
                k -= 1
            starts.add(k)
        for k in sorted(starts):
            end = k
            while continued(src[end]):
                end += 1
            stmt = "\n".join(src[k : end + 1])
            new = rewrite_condition(stmt)
            if new != stmt:
                src[k : end + 1] = new.split("\n")
                print(f"{path}:{k+1}: {new.strip()}")
        open(path, "w", newline="").write("\n".join(src))


if __name__ == "__main__":
    main()
