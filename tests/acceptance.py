"""Cold-tab acceptance run of tests/sparse_plot_checks.m against a built site.

Starts a static http.server on SITE_DIR, opens the JupyterLite REPL in a fresh
headless Chromium profile (cold cache) with the whole script as one cell, and
reports: bytes transferred, time to kernel banner, time to the first result,
the cell's text output, figure counts, and a full-page screenshot.

Usage: python tests/acceptance.py SITE_DIR SCREENSHOT.png [SCRIPT.m]
"""
import functools, http.server, os, socketserver, sys, threading, time, urllib.parse
from playwright.sync_api import sync_playwright

site, shot = sys.argv[1], sys.argv[2]
script = sys.argv[3] if len(sys.argv) > 3 else os.path.join(os.path.dirname(__file__), "sparse_plot_checks.m")
code = open(script).read()

class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass
Handler = functools.partial(Quiet, directory=site)
httpd = socketserver.ThreadingTCPServer(("127.0.0.1", 0), Handler)
port = httpd.server_address[1]
threading.Thread(target=httpd.serve_forever, daemon=True).start()

url = (f"http://127.0.0.1:{port}/repl/index.html?kernel=xoctave&toolbar=1&code="
       + urllib.parse.quote(code))

PROBE = """() => [...document.querySelectorAll('.jp-CodeConsole-content .jp-Cell')].map(c => ({
  text: [...c.querySelectorAll('.jp-OutputArea-output')].map(o => o.innerText).join('\\n'),
  plotly: c.querySelectorAll('.js-plotly-plot').length,
  imgs: c.querySelectorAll('.jp-OutputArea-output img').length }))"""

with sync_playwright() as p:
    browser = p.chromium.launch()
    ctx = browser.new_context(viewport={"width": 1100, "height": 1600})
    page = ctx.new_page()
    # Count every finished request, including those made by the kernel's web
    # worker (a page-level CDP session does not see worker traffic).
    cdp = ctx.new_cdp_session(page)
    cdp.send("Network.setCacheDisabled", {"cacheDisabled": True})
    nbytes, big, fetched = [0], {}, []
    def done(req):
        try:
            n = req.sizes()["responseBodySize"]
        except Exception:
            return
        nbytes[0] += n
        fetched.append((req.url, n))
        if n > 2_000_000:
            big[req.url] = n
    ctx.on("requestfinished", done)
    errors = []
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)

    t0 = time.time(); page.goto(url)
    t_banner = t_first = None
    cells = []
    while time.time() - t0 < 600:
        cells = page.evaluate(PROBE)
        if t_banner is None and "GNU Octave, version" in page.inner_text("body"):
            t_banner = time.time() - t0
        if t_first is None and len(cells) > 1 and cells[1]["text"].strip():
            t_first = time.time() - t0
        if any("DONE-MARKER" in c["text"] for c in cells):
            break
        time.sleep(0.25)
    t_done = time.time() - t0
    time.sleep(2)
    cells = page.evaluate(PROBE)
    page.screenshot(path=shot, full_page=True)
    browser.close()
httpd.shutdown()
import json
with open(shot + ".fetched.json", "w") as f:   # for tests/compressed_size.py
    json.dump([[u.split(str(port), 1)[-1].split("?")[0], n] for u, n in fetched], f)

print(f"transferred {nbytes[0]/1e6:.1f} MB; banner {t_banner and round(t_banner,1)} s; "
      f"first result {t_first and round(t_first,1)} s; done {t_done:.1f} s")
for u, n in sorted(big.items(), key=lambda kv: -kv[1]):
    print(f"   {n/1e6:6.1f} MB  {u.split(str(port),1)[-1][:110]}")
for i, c in enumerate(cells[1:], 1):
    print(f"--- cell {i}: plotly figures {c['plotly']}, images {c['imgs']}")
    print(c["text"])
print("console errors:", len(errors))
for e in errors[:8]:
    print("   ", e[:200])
