"""Type an Octave script into the Edge Tools playground, run it, report output.

Usage: python drive_edgetools.py SCRIPT.m SCREENSHOT [TIMEOUT_S]
"""
import sys, time
from playwright.sync_api import sync_playwright
code, shot = open(sys.argv[1]).read(), sys.argv[2]
timeout = float(sys.argv[3]) if len(sys.argv) > 3 else 180
with sync_playwright() as p:
    b = p.chromium.launch(); pg = b.new_page(viewport={"width": 1300, "height": 1400})
    sizes = []
    pg.on("response", lambda r: sizes.append((r.url, r.headers.get("content-length"))) if "cdn.edgetools.io" in r.url else None)
    pg.goto("https://app.edgetools.io/octave"); time.sleep(4)
    labels = pg.evaluate("() => [...document.querySelectorAll('button')].map(b => b.getAttribute('aria-label') || b.title || b.innerText.trim())")
    print("buttons:", labels)
    ed = pg.locator(".cm-content").first
    ed.click(); pg.keyboard.press("Control+A"); pg.keyboard.press("Delete")
    pg.evaluate("""(code) => { const v = document.querySelector('.cm-content').cmView?.view;
        if (v) v.dispatch({changes: {from: 0, to: v.state.doc.length, insert: code}}); return !!v; }""", code)
    if pg.locator(".cm-content").inner_text().strip() == "":
        pg.keyboard.insert_text(code)
    t0 = time.time()
    run = pg.locator("button[aria-label*='Run' i], button[title*='Run' i]").first
    run.click()
    out = ""
    while time.time() - t0 < timeout:
        out = pg.evaluate("() => document.body.innerText")
        if "DONE-MARKER" in out.split("DONE-MARKER", 1)[-1] or out.count("DONE-MARKER") >= 2:
            break
        time.sleep(1)
    print(f"finished after {time.time() - t0:.1f} s")
    tail = out[out.find("main.m"):] if "main.m" in out else out
    print(tail[-4000:])
    print("canvas:", pg.locator("canvas").count(), "img:", pg.locator("img").count(), "svg:", pg.locator("svg").count())
    for u, n in sizes:
        print("  fetched", n, u[:160])
    pg.screenshot(path=shot, full_page=True)
    b.close()
