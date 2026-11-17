"""Load a page headlessly, log network requests and visible controls.

Usage: python probe_page.py URL WAIT_S SCREENSHOT
"""
import sys, time
from playwright.sync_api import sync_playwright
url, wait, shot = sys.argv[1], float(sys.argv[2]), sys.argv[3]
with sync_playwright() as p:
    b = p.chromium.launch(); pg = b.new_page(viewport={"width": 1300, "height": 1000})
    reqs = []
    pg.on("response", lambda r: reqs.append((r.status, r.url, r.headers.get("content-length"))))
    pg.goto(url); time.sleep(wait)
    for s, u, n in reqs:
        if any(k in u for k in ("wasm", "octave", "worker", ".data", "cdn")) or (n and int(n) > 1_000_000):
            print(s, n, u[:200])
    print("BUTTONS:", [t.strip() for t in pg.locator("button").all_inner_texts() if t.strip()][:40])
    print("TEXTAREAS:", pg.locator("textarea").count(), "CM:", pg.locator(".cm-content").count(), "monaco:", pg.locator(".monaco-editor").count())
    pg.screenshot(path=shot)
    b.close()
