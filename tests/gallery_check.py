"""Click Run on examples of site/gallery in cold headless Chromium tabs, one
example per tab, and record the time until EigTool's figure (a plotly plot
with traces) appears, any error output, and a screenshot of the REPL frame.

Usage: python tests/gallery_check.py SITE_DIR|URL OUT_DIR [EXAMPLE ...]
SITE_DIR is served on a local port; a URL is used as the site root directly.
EXAMPLE is a Gateway page name (randense, randand, snail, specdiff,
convdiff, orrsomm, davahosc, landau); default all. With PAGE=emt it checks
the EMT page instead (examples line, capbank, fill).
Needs PLAYWRIGHT_BROWSERS_PATH=gitignore/lite/browsers.
"""
import functools, http.server, os, socketserver, sys, threading, time
from playwright.sync_api import sync_playwright

site, out = sys.argv[1], sys.argv[2]
PAGE = os.environ.get("PAGE", "gallery")
DEFAULT = {"gallery": ["randense", "randand", "snail", "specdiff", "convdiff", "orrsomm", "davahosc", "landau"],
           "emt": ["line", "capbank", "fill"]}
# EigTool's figure is shown empty first and is done when it has the contour,
# eigenvalue and colour bar traces; the EMT figures have two or three lines.
MIN_TRACES = {"gallery": 3, "emt": 2}[PAGE]
names = sys.argv[3:] or DEFAULT[PAGE]
os.makedirs(out, exist_ok=True)

class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass

if site.startswith(("http://", "https://")):
    httpd, root = None, site.rstrip("/")
else:
    httpd = socketserver.ThreadingTCPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=site))
    root = f"http://127.0.0.1:{httpd.server_address[1]}"
    threading.Thread(target=httpd.serve_forever, daemon=True).start()

STATE = """name => {
  const block = document.querySelector(`.example[data-page="${name}"]`);
  const frame = block.querySelector('iframe');
  const doc = frame && frame.contentDocument;
  const content = doc && doc.querySelector('.jp-CodeConsole-content');
  if (!content) return {ready: false};
  const plots = [...content.querySelectorAll('.js-plotly-plot')];
  return {ready: true,
          figures: plots.length,
          traces: plots.map(p => p.querySelectorAll('.scatterlayer .trace').length),
          errors: [...content.querySelectorAll('.jp-OutputArea-output[data-mime-type="application/vnd.jupyter.stderr"]')].map(e => e.innerText).filter(t => /^error:/m.test(t)).map(t => t.slice(0, 300)),
          warnings: [...content.querySelectorAll('.jp-OutputArea-output[data-mime-type="application/vnd.jupyter.stderr"]')].map(e => e.innerText).filter(t => !/^error:/m.test(t)).map(t => t.slice(0, 300)),
          status: block.querySelector('.status').textContent};
}"""

with sync_playwright() as p:
    browser = p.chromium.launch()
    for name in names:
        page = browser.new_context(viewport={"width": 1100, "height": 1400}).new_page()
        crashed = []
        page.on("crash", lambda: crashed.append(True))
        page.goto(f"{root}/{PAGE}/index.html")
        page.click(f'.example[data-page="{name}"] button')
        t0 = time.time()
        state = {}
        while time.time() - t0 < 600 and not crashed:
            try:
                state = page.evaluate(STATE, name)
            except Exception as e:
                state = {"evaluate_error": str(e)[:200]}
                break
            if state.get("ready") and (sum(state["traces"]) >= MIN_TRACES or state["errors"]):
                break
            time.sleep(0.5)
        dt = time.time() - t0
        if not crashed:
            time.sleep(3)   # let the figure settle
            state = page.evaluate(STATE, name)
            page.locator(f'.example[data-page="{name}"] iframe').screenshot(path=os.path.join(out, name + ".png"))
        print(f"{name:9s} {'CRASHED' if crashed else ''} {dt:6.1f} s  figures {state.get('figures')} traces {state.get('traces')} "
              f"errors {state.get('errors')} warnings {state.get('warnings')} status '{state.get('status')}'", flush=True)
        page.context.close()
    browser.close()
if httpd:
    httpd.shutdown()
