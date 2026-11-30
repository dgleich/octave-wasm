"""Cold-tab check of the embedded REPL on SITE_DIR/embed/index.html
(the built site, by default /tmp/octave-wasm/dist).

Serves SITE_DIR statically, opens embed/index.html, clicks Run, and waits for
the Octave output ("residual") inside the iframe. Reports the time from page
load to the first result, the bytes transferred, and the number of Plotly
figures, and saves a screenshot.  Usage: python tests/embed_check.py SITE_DIR SHOT.png
"""
import functools, http.server, socketserver, sys, threading, time
from playwright.sync_api import sync_playwright

site, shot = sys.argv[1], sys.argv[2]
class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass
httpd = socketserver.ThreadingTCPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=site))
port = httpd.server_address[1]
threading.Thread(target=httpd.serve_forever, daemon=True).start()

with sync_playwright() as p:
    browser = p.chromium.launch()
    ctx = browser.new_context(viewport={"width": 1000, "height": 1400})
    page = ctx.new_page()
    nbytes = [0]
    ctx.on("requestfinished", lambda r: nbytes.__setitem__(0, nbytes[0] + r.sizes()["responseBodySize"]))
    t0 = time.time()
    page.goto(f"http://127.0.0.1:{port}/embed/index.html")
    page.click("button")
    frame = None
    text = ""
    while time.time() - t0 < 300:
        frame = page.frame_locator("iframe")
        try:
            text = frame.locator(".jp-OutputArea-output").all_inner_texts()
        except Exception:
            text = []
        if any("residual" in t for t in text):
            break
        time.sleep(0.25)
    t_first = time.time() - t0
    time.sleep(6)
    nfig = frame.locator(".js-plotly-plot").count()
    out = [t for t in frame.locator(".jp-OutputArea-output").all_inner_texts() if "residual" in t]
    page.screenshot(path=shot, full_page=True)
    browser.close()
httpd.shutdown()
print(f"first result {t_first:.1f} s after page load; transferred {nbytes[0]/1e6:.1f} MB; plotly figures {nfig}")
print(out[0].strip() if out else "NO RESULT")
