"""Drive the JupyterLite Octave REPL headlessly and report what each cell printed.

Usage: python drive_repl.py URL_FILE SCREENSHOT [TIMEOUT_S]

URL_FILE holds a JupyterLite REPL URL whose `code=` parameters are the cells
to run. The script waits until a cell prints "elapsed", then dumps each
output area's text and notes any images, SVG, or Plotly plots it contains.
"""
import json
import sys
import time

from playwright.sync_api import sync_playwright

url = open(sys.argv[1]).read().strip()
shot = sys.argv[2]
timeout = float(sys.argv[3]) if len(sys.argv) > 3 else 300

PROBE = """() => {
  const cells = [...document.querySelectorAll('.jp-CodeConsole-content .jp-Cell')];
  return cells.map(c => {
    const outs = [...c.querySelectorAll('.jp-OutputArea-output')];
    return {
      input: (c.querySelector('.jp-InputArea .cm-content') || {}).innerText || '',
      text: outs.map(o => o.innerText).join('\\n'),
      imgs: c.querySelectorAll('.jp-OutputArea-output img').length,
      svgs: c.querySelectorAll('.jp-OutputArea-output svg').length,
      plotly: c.querySelectorAll('.js-plotly-plot, .plotly').length,
      mimes: outs.map(o => o.getAttribute('data-mime-type')).filter(Boolean),
    };
  });
}"""

with sync_playwright() as p:
    browser = p.chromium.launch()
    page = browser.new_page(viewport={"width": 1100, "height": 1600})
    logs = []
    page.on("console", lambda m: logs.append(f"[{m.type}] {m.text}"))
    t0 = time.time()
    page.goto(url)
    first_output = None
    cells = []
    while time.time() - t0 < timeout:
        cells = page.evaluate(PROBE)
        if first_output is None and any(c["text"].strip() for c in cells):
            first_output = time.time() - t0
        if any("elapsed" in c["text"] for c in cells):
            break
        time.sleep(1)
    total = time.time() - t0
    time.sleep(2)
    cells = page.evaluate(PROBE)
    page.screenshot(path=shot, full_page=True)
    browser.close()

print(f"first output after {first_output} s, last after {total:.1f} s")
for i, c in enumerate(cells):
    print(f"--- cell {i}: {c['input'][:90]!r}")
    print("    mimes:", c["mimes"], "imgs:", c["imgs"], "svgs:", c["svgs"], "plotly:", c["plotly"])
    for line in c["text"].splitlines()[:12]:
        print("   ", line)
errs = [l for l in logs if l.startswith("[error]")]
print(f"console errors: {len(errs)}")
for l in errs[:10]:
    print("   ", l[:300])
