"""Estimate what a cold load costs from a compressing static host.

Reads the <screenshot>.fetched.json written by tests/acceptance.py and the
site directory, and sums raw, gzip -9 and brotli -q 11 sizes of the files a
cold load actually fetched. Usage: python tests/compressed_size.py SITE_DIR FETCHED.json
"""
import gzip, json, os, sys
try:
    import brotli
except ImportError:
    brotli = None
site, fetched = sys.argv[1], json.load(open(sys.argv[2]))
raw = gz = br = 0
rows = []
# The same file can appear twice (the kernel worker's request and a duplicate
# requestfinished event); count each path once.
for path in dict.fromkeys(p for p, _ in fetched):
    f = os.path.join(site, path.lstrip("/"))
    if not os.path.isfile(f):
        f = os.path.join(f, "index.html")
    if not os.path.isfile(f):
        continue
    data = open(f, "rb").read()
    g = len(gzip.compress(data, 9))
    b = len(brotli.compress(data, quality=11)) if brotli else 0
    raw += len(data); gz += g; br += b
    rows.append((len(data), g, b, path))
print(f"{len(rows)} files: raw {raw/1e6:.1f} MB, gzip {gz/1e6:.1f} MB, brotli {br/1e6:.1f} MB")
for r, g, b, p in sorted(rows, reverse=True)[:8]:
    print(f"  {r/1e6:6.1f} -> gzip {g/1e6:5.1f} brotli {b/1e6:5.1f}  {p}")
