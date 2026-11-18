"""Copy the byval/sret parameter attributes of declared functions onto their
call sites in an LLVM IR file (in place).

emscripten-forge's flang 20 for wasm32 passes C complex arguments and results
through memory and declares e.g. `@cabs(ptr byval({double,double}) align 4)`,
but emits the calls without the attribute: `call double @cabs(ptr %t)`.
LLVM knows cabs/csqrt/cexp as libm functions that read no memory through
their arguments, so at -O2 and above it deletes the store that fills %t and
cabs reads garbage (LAPACK's dzsum1 returns 0, complex rcond is ~1e-28).
With byval on the call, the call reads %t and the store stays.

Usage: python add_call_abi_attrs.py FILE.ll
Fails if a call to such a function cannot be matched to its declaration.
"""
import re, sys

ATTR = re.compile(r"\b(byval\([^()]*\)|sret\([^()]*\))(\s+align\s+\d+)?")


def split_top(s):
    """Split s on commas outside (), {}, [], <>."""
    parts, depth, cur = [], 0, []
    for ch in s:
        if ch in "({[<":
            depth += 1
        elif ch in ")}]>":
            depth -= 1
        if ch == "," and depth == 0:
            parts.append("".join(cur).strip())
            cur = []
        else:
            cur.append(ch)
    if "".join(cur).strip():
        parts.append("".join(cur).strip())
    return parts


def arglist(line, start):
    """Return (end, text) of the parenthesized list starting at line[start]=='('."""
    depth = 0
    for i in range(start, len(line)):
        if line[i] == "(":
            depth += 1
        elif line[i] == ")":
            depth -= 1
            if depth == 0:
                return i, line[start + 1:i]
    raise ValueError("unbalanced parentheses: " + line)


path = sys.argv[1]
lines = open(path).read().split("\n")

# Parameter attributes of every function declared or defined with byval/sret.
wanted = {}
for line in lines:
    m = re.match(r"(declare|define)\b.*?@([\w.$]+)\(", line)
    if not m or not ATTR.search(line):
        continue
    end, params = arglist(line, m.end() - 1)
    attrs = []
    for p in split_top(params):
        a = ATTR.search(p)
        attrs.append(a.group(0) if a else None)
    wanted[m.group(2)] = attrs

changed = 0
if wanted:
    call = re.compile(r"\bcall\b[^@]*@(" + "|".join(map(re.escape, wanted)) + r")\(")
    for n, line in enumerate(lines):
        if line.startswith(("declare", "define")):
            continue
        m = call.search(line)
        if not m:
            continue
        name = m.group(1)
        end, args = arglist(line, m.end() - 1)
        parts = split_top(args)
        attrs = wanted[name]
        if len(parts) != len(attrs):
            sys.exit(f"{path}:{n+1}: call to {name} has {len(parts)} arguments, declared with {len(attrs)}")
        new = []
        for p, a in zip(parts, attrs):
            if a and not ATTR.search(p):
                ty, _, rest = p.partition(" ")
                if ty != "ptr":
                    sys.exit(f"{path}:{n+1}: argument '{p}' of {name} is not a pointer")
                p = f"ptr {a} {rest}"
                changed += 1
            new.append(p)
        lines[n] = line[:m.end()] + ", ".join(new) + line[end:]

open(path, "w").write("\n".join(lines))
if changed:
    print(f"add_call_abi_attrs: {path}: {changed} arguments", file=sys.stderr)
