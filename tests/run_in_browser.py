"""Run an Octave script in the JupyterLite REPL in a cold headless Chromium and
stream what happens: each new output as it appears (with the time since page
load), console errors, and a crash if the tab dies. Ends at DONE-MARKER, a
crash or the time limit, then saves a full-page screenshot.

Usage: python tests/run_in_browser.py SITE_DIR|URL SCRIPT.m SHOT.png [SECONDS]
SITE_DIR is served on a local port; a URL (e.g. https://dgleich.github.io/octave-wasm)
is used as the site root directly.
Needs PLAYWRIGHT_BROWSERS_PATH=gitignore/lite/browsers. With PLOTLY_DUMP=FILE
set, every plotly figure the kernel sends is also written to FILE (JSON lines,
one per display update), to inspect what a figure looked like before a crash.
"""
import functools, json, os, http.server, socketserver, sys, threading, time, urllib.parse
from playwright.sync_api import sync_playwright

site, script, shot = sys.argv[1:4]
limit = float(sys.argv[4]) if len(sys.argv) > 4 else 600
code = open(script).read() + "\ndisp('DONE-MARKER')\n"

class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass

if site.startswith(("http://", "https://")):
    httpd, root = None, site.rstrip("/")
else:
    httpd = socketserver.ThreadingTCPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=site))
    root = f"http://127.0.0.1:{httpd.server_address[1]}"
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
url = root + "/repl/index.html?kernel=xoctave&code=" + urllib.parse.quote(code)

OUTS = """() => [...document.querySelectorAll('.jp-CodeConsole-content .jp-OutputArea-output')].map(o =>
  o.querySelector('.js-plotly-plot') ? '[plotly figure: ' + o.querySelectorAll('.js-plotly-plot .scatterlayer .trace').length + ' traces]'
                                     : o.innerText)"""

with sync_playwright() as p:
    # BROWSER=firefox runs Playwright's Firefox instead of Chromium.
    # CHROMIUM_ARGS (space-separated) adds Chromium switches, e.g. logging.
    if os.environ.get("BROWSER") == "firefox":
        browser = p.firefox.launch()
    else:
        browser = p.chromium.launch(args=os.environ.get("CHROMIUM_ARGS", "").split())
    ctx = browser.new_context(viewport={"width": 1100, "height": 1600})
    dump = os.environ.get("PLOTLY_DUMP")
    if dump:
        # The kernel runs in a web worker; record its plotly messages as they
        # arrive and hand each to Python before the page renders it.
        dumpf = open(dump, "w")
        ctx.expose_binding("__plotlyDump", lambda src, s: (dumpf.write(s + "\n"), dumpf.flush()))
        ctx.add_init_script("""(() => {
          const W = window.Worker;
          window.Worker = function (...a) {
            const w = new W(...a);
            w.addEventListener('message', e => {
              try {
                const s = JSON.stringify(e.data);
                if (s && s.includes('application/vnd.plotly.v1+json')) window.__plotlyDump(s);
              } catch (err) {}
            });
            return w;
          };
          window.Worker.prototype = W.prototype;
        })();""")
    ctx.add_init_script("Error.stackTraceLimit = 200;")
    page = ctx.new_page()
    t0 = time.time()
    stamp = lambda: f"{time.time() - t0:6.1f}s"
    crashed = []
    page.on("crash", lambda: crashed.append(stamp()))
    page.on("pageerror", lambda e: print(stamp(), "pageerror", (e.stack or str(e))[:6000]))
    page.on("console", lambda m: print(stamp(), "console", m.type, m.text[:1500]) if m.type in ("error", "warning") else None)
    page.goto(url)
    shown = []   # text printed so far for each output element
    while time.time() - t0 < limit and not crashed:
        try:
            outs = page.evaluate(OUTS)
        except Exception as e:
            print(stamp(), "evaluate failed:", str(e)[:200])
            break
        # Stream text is appended to an existing output element, so print
        # whatever is new in each element, not only new elements.
        for i, o in enumerate(outs):
            old = shown[i] if i < len(shown) else ""
            if o != old:
                new = o[len(old):] if o.startswith(old) else o
                print(stamp(), "OUT", new.strip()[:2000])
                if i < len(shown):
                    shown[i] = o
                else:
                    shown.append(o)
        if any("DONE-MARKER" in o for o in outs):
            break
        time.sleep(0.5)
    if crashed:
        print(crashed[0], "TAB CRASHED")
    else:
        time.sleep(2)
        page.screenshot(path=shot, full_page=True)
    browser.close()
if httpd:
    httpd.shutdown()
