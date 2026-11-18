"""Run an Octave script in the JupyterLite REPL in a cold headless Chromium and
stream what happens: each new output as it appears (with the time since page
load), console errors, and a crash if the tab dies. Ends at DONE-MARKER, a
crash or the time limit, then saves a full-page screenshot.

Usage: python tests/run_in_browser.py SITE_DIR SCRIPT.m SHOT.png [SECONDS]
Needs PLAYWRIGHT_BROWSERS_PATH=gitignore/lite/browsers.
"""
import functools, http.server, socketserver, sys, threading, time, urllib.parse
from playwright.sync_api import sync_playwright

site, script, shot = sys.argv[1:4]
limit = float(sys.argv[4]) if len(sys.argv) > 4 else 600
code = open(script).read() + "\ndisp('DONE-MARKER')\n"

class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass

httpd = socketserver.ThreadingTCPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=site))
port = httpd.server_address[1]
threading.Thread(target=httpd.serve_forever, daemon=True).start()
url = (f"http://127.0.0.1:{port}/repl/index.html?kernel=xoctave&code=" + urllib.parse.quote(code))

OUTS = """() => [...document.querySelectorAll('.jp-CodeConsole-content .jp-OutputArea-output')].map(o =>
  o.querySelector('.js-plotly-plot') ? '[plotly figure: ' + o.querySelectorAll('.js-plotly-plot .scatterlayer .trace').length + ' traces]'
                                     : o.innerText)"""

with sync_playwright() as p:
    browser = p.chromium.launch()
    page = browser.new_context(viewport={"width": 1100, "height": 1600}).new_page()
    t0 = time.time()
    stamp = lambda: f"{time.time() - t0:6.1f}s"
    crashed = []
    page.on("crash", lambda: crashed.append(stamp()))
    page.on("console", lambda m: print(stamp(), "console", m.type, m.text[:300]) if m.type in ("error", "warning") else None)
    page.goto(url)
    seen = 0
    while time.time() - t0 < limit and not crashed:
        try:
            outs = page.evaluate(OUTS)
        except Exception as e:
            print(stamp(), "evaluate failed:", str(e)[:200])
            break
        for o in outs[seen:]:
            print(stamp(), "OUT", o.strip()[:2000])
        seen = max(seen, len(outs))
        if any("DONE-MARKER" in o for o in outs):
            break
        time.sleep(0.5)
    if crashed:
        print(crashed[0], "TAB CRASHED")
    else:
        time.sleep(2)
        page.screenshot(path=shot, full_page=True)
    browser.close()
httpd.shutdown()
