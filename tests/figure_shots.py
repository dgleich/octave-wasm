# Run an Octave script in the JupyterLite REPL (headless Chromium) and save a
# screenshot of every plotly figure as OUT_DIR/figNN.png, with its trace count
# and types. Usage: python tests/figure_shots.py SITE_DIR SCRIPT.m OUT_DIR
# Needs PLAYWRIGHT_BROWSERS_PATH=gitignore/lite/browsers.
# generated: claude-opus-5-5 2026-12-03 (LLM-written)
import functools, http.server, socketserver, sys, threading, urllib.parse, json, time
from playwright.sync_api import sync_playwright
site, script, out = sys.argv[1:4]
REMOTE = site.startswith("http")
code = open(script).read() + "\ndisp('DONE-MARKER')\n"
class Q(http.server.SimpleHTTPRequestHandler):
    def log_message(self,*a): pass
if not REMOTE: httpd = socketserver.ThreadingTCPServer(("127.0.0.1",0), functools.partial(Q, directory=site))
if not REMOTE: threading.Thread(target=httpd.serve_forever, daemon=True).start()
url = (site.rstrip("/") if REMOTE else f"http://127.0.0.1:{httpd.server_address[1]}") + f"/repl/index.html?kernel=xoctave&showBanner=0&code=" + urllib.parse.quote(code)
with sync_playwright() as p:
    b = p.chromium.launch(); pg = b.new_page(viewport={'width':900,'height':900})
    errs=[]; pg.on('console', lambda m: errs.append(m.text) if m.type=='error' else None)
    pg.goto(url)
    t0=time.time()
    while time.time()-t0 < 300:
        txt = pg.evaluate("() => [...document.querySelectorAll('.jp-CodeConsole-content .jp-OutputArea-output')].map(e=>e.innerText).join(' ')")
        if 'DONE-MARKER' in txt: break
        time.sleep(1)
    time.sleep(3)
    stderr = pg.evaluate("""() => [...document.querySelectorAll('.jp-OutputArea-output[data-mime-type="application/vnd.jupyter.stderr"]')].map(e=>e.innerText)""")
    print('STDERR', json.dumps(stderr)[:3000])
    figs = pg.query_selector_all('.js-plotly-plot')
    for i, f in enumerate(figs):
        info = f.evaluate("g => ({n: (g.data||[]).length, types: [...new Set((g.data||[]).map(d=>d.type||'scatter'))], ann: ((g.layout||{}).annotations||[]).map(a=>a.text).join(' | ').slice(0,80)})")
        f.scroll_into_view_if_needed(); f.screenshot(path=f"{out}/fig{i+1:02d}.png")
        print(f"fig{i+1:02d}", json.dumps(info))
    print('console errors', [e for e in errs if 'codemirror' not in e][:10])
    b.close()
