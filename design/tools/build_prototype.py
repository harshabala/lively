"""Build a clickable HTML prototype from design/<slug>.fig and design/flows.json (coordinator, 2026-11-30).

Usage: python3 -I build_prototype.py <repo>
Requires the openpencil CLI (0.17.0) on PATH. Python 3 standard library only.

OpenPencil 0.17 cannot store prototype links, so they live in design/flows.json beside the .fig:
  {"page": "Screens",                       # page that holds the screens
   "start": "Screen / New tab",             # first screen in Free explore
   "links": [{"from": "Screen / New tab", "hotspot": "Button / Start session",
              "to": "Screen / Check-in", "label": "Start session", "back": false}],
   "flows": [{"name": "First focus session", "screens": ["Screen / New tab", "Screen / Check-in"]}]}

Screens are top-level frames on the page, or frames at any depth whose name starts with "Screen /". A hotspot is the
first descendant of the `from` screen (depth-first) with that exact name. Every consecutive pair of screens in a flow
needs a link. On any problem every problem is printed and the script exits 1 without writing anything.

Writes design/prototype/ (replaced on every run):
  index.html               self-contained player (no CDN, works from file://); honours #flow=<n>&step=<k>, 1-based
  screens/<safe-name>.png  each screen exported at 2x
  manifest.json            screens, links (with hotspot bounds), flows, generated time; read by build_prototype_hub.py
"""

import datetime as dt
import html
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

SCALE = 2

FIND_JS = r"""
const REQ = __REQ__;
const page = figma.root.children.find(p => p.name === REQ.page);
if (!page) return { page: null, pages: figma.root.children.map(p => p.name) };
function bounds(n) {
  const b = n.absoluteBoundingBox;
  if (b) return { x: b.x, y: b.y, w: b.width, h: b.height };
  // Fallback: accumulate x/y through ancestors up to the page.
  let x = 0, y = 0, c = n;
  while (c && c.type !== "PAGE") { x += c.x || 0; y += c.y || 0; c = c.parent; }
  return { x, y, w: n.width, h: n.height };
}
function dfs(node, pred) {  // depth-first, pre-order, document order
  for (const c of (node.children || [])) {
    if (pred(c)) return c;
    const hit = dfs(c, pred);
    if (hit) return hit;
  }
  return null;
}
function countAll(node, pred) {
  let n = 0;
  for (const c of (node.children || [])) { if (pred(c)) n++; n += countAll(c, pred); }
  return n;
}
const screens = {};
for (const name of REQ.screens) {
  let s = page.children.find(c => c.name === name && "children" in c);
  if (!s && name.startsWith("Screen /")) s = dfs(page, c => c.name === name && "children" in c);
  if (!s) { screens[name] = null; continue; }
  const sb = bounds(s);
  screens[name] = { id: s.id, type: s.type, w: sb.w, h: sb.h, x: sb.x, y: sb.y,
                    dupes: countAll(page, c => c.name === name && "children" in c) };
}
const hotspots = [];
for (const [from, hs] of REQ.hotspots) {
  const s = screens[from];
  if (!s) { hotspots.push(null); continue; }
  const sn = figma.getNodeById(s.id);
  const h = dfs(sn, c => c.name === hs);
  if (!h) { hotspots.push(null); continue; }
  const b = bounds(h);
  hotspots.push({ id: h.id, type: h.type, x: b.x - s.x, y: b.y - s.y, w: b.w, h: b.h, visible: h.visible !== false });
}
return { page: page.name, screens, hotspots };
"""


def fail(problems: list[str]) -> None:
    print(f"build_prototype: {len(problems)} problem(s), nothing written:", file=sys.stderr)
    for p in problems:
        print(f"  - {p}", file=sys.stderr)
    sys.exit(1)


def safe_name(name: str) -> str:
    s = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")
    return s or "screen"


def run_eval(fig: Path, js: str) -> dict:
    res = subprocess.run(["openpencil", "eval", str(fig), "--stdin"], input=js, text=True, capture_output=True)
    out = res.stdout.strip()
    if res.returncode or not out.startswith("{"):
        fail([f"openpencil eval failed (exit {res.returncode}): {(res.stderr or out)[-1500:]}"])
    return json.loads(out)


def main() -> None:
    if len(sys.argv) != 2:
        print(__doc__.strip().splitlines()[2], file=sys.stderr)
        sys.exit(2)
    repo = Path(sys.argv[1]).resolve()
    design = repo / "design"
    problems: list[str] = []
    try:
        cfg = json.loads((design / "fig.json").read_text(encoding="utf-8"))
        flows_cfg = json.loads((design / "flows.json").read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as e:
        fail([f"cannot read design/fig.json or design/flows.json: {e}"])
    slug = cfg.get("slug")
    product = cfg.get("product") or slug
    if not slug:
        fail(["design/fig.json has no \"slug\""])
    fig = design / f"{slug}.fig"
    if not fig.exists():
        fail([f"missing {fig.relative_to(repo)}"])

    page = flows_cfg.get("page", "Screens")
    start = flows_cfg.get("start")
    links = flows_cfg.get("links", [])
    flows = flows_cfg.get("flows", [])
    if not start:
        problems.append("flows.json has no \"start\"")
    for i, ln in enumerate(links):
        for k in ("from", "hotspot", "to"):
            if not isinstance(ln.get(k), str) or not ln.get(k):
                problems.append(f"links[{i}] is missing \"{k}\"")
    for i, fl in enumerate(flows):
        if not fl.get("name"):
            problems.append(f"flows[{i}] has no \"name\"")
        if not fl.get("screens"):
            problems.append(f"flows[{i}] ({fl.get('name', '?')}) has no screens")
    if problems:
        fail(problems)

    names: list[str] = []
    for n in [start] + [x for ln in links for x in (ln["from"], ln["to"])] + [s for fl in flows for s in fl["screens"]]:
        if n not in names:
            names.append(n)
    req = {"page": page, "screens": names, "hotspots": [[ln["from"], ln["hotspot"]] for ln in links]}
    found = run_eval(fig, FIND_JS.replace("__REQ__", json.dumps(req)))
    if found.get("page") is None:
        fail([f"page \"{page}\" not found in {fig.name} (pages: {', '.join(found.get('pages', []))})"])
    screens = found["screens"]

    for n in names:
        if screens.get(n) is None:
            problems.append(f"screen \"{n}\" not found on page \"{page}\"")
        elif screens[n]["dupes"] > 1:
            print(f"warning: {screens[n]['dupes']} frames are named \"{n}\"; using the first", file=sys.stderr)
    for i, (ln, hs) in enumerate(zip(links, found["hotspots"])):
        if screens.get(ln["from"]) is not None and hs is None:
            problems.append(f"links[{i}]: hotspot \"{ln['hotspot']}\" not found inside \"{ln['from']}\"")
        if hs is not None and not hs["visible"]:
            print(f"warning: links[{i}] hotspot \"{ln['hotspot']}\" is hidden", file=sys.stderr)
    pairs = {(ln["from"], ln["to"]) for ln in links}
    for fl in flows:
        seq = fl["screens"]
        for a, b in zip(seq, seq[1:]):
            if (a, b) not in pairs:
                problems.append(f"flow \"{fl['name']}\": no link from \"{a}\" to \"{b}\"")
    if problems:
        fail(problems)

    # Deterministic file names: assign in sorted order so duplicates get stable -2, -3 suffixes.
    files: dict[str, str] = {}
    used: set[str] = set()
    for n in sorted(names):
        base, k = safe_name(n), 1
        cand = base
        while cand in used:
            k += 1
            cand = f"{base}-{k}"
        used.add(cand)
        files[n] = f"screens/{cand}.png"

    out_dir = design / "prototype"
    tmp = Path(tempfile.mkdtemp(prefix=".prototype-", dir=design))
    try:
        (tmp / "screens").mkdir()
        for n in names:
            res = subprocess.run(["openpencil", "export", str(fig), "-f", "png", "--node", screens[n]["id"],
                                  "-s", str(SCALE), "-o", str(tmp / files[n])], capture_output=True, text=True)
            if res.returncode or not (tmp / files[n]).exists():
                fail([f"export of \"{n}\" failed: {(res.stderr or res.stdout)[-800:]}"])

        now = dt.datetime.now().astimezone()
        manifest = {
            "product": product, "slug": slug, "fig": f"{slug}.fig", "page": page, "start": start,
            "generated": now.isoformat(timespec="seconds"), "scale": SCALE,
            "screens": [{"name": n, "id": screens[n]["id"], "file": files[n],
                         "width": round(screens[n]["w"], 2), "height": round(screens[n]["h"], 2)} for n in names],
            "links": [{"from": ln["from"], "hotspot": ln["hotspot"], "to": ln["to"],
                       "label": ln.get("label") or ln["hotspot"], "back": bool(ln.get("back")),
                       "bounds": {k: round(hs[k], 2) for k in ("x", "y", "w", "h")}}
                      for ln, hs in zip(links, found["hotspots"])],
            "flows": [{"name": fl["name"], "screens": fl["screens"]} for fl in flows],
        }
        (tmp / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        page_html = (TEMPLATE
                     .replace("__TITLE__", html.escape(f"{product} prototype"))
                     .replace("__DATA__", json.dumps(manifest, ensure_ascii=False).replace("</", "<\\/"))
                     .replace("__FOOTER__", html.escape(f"Built from {slug}.fig on {now.strftime('%Y-%m-%d %H:%M')}")))
        (tmp / "index.html").write_text(page_html, encoding="utf-8")
        if out_dir.exists():
            shutil.rmtree(out_dir)
        tmp.rename(out_dir)
    finally:
        if tmp.exists():
            shutil.rmtree(tmp)
    print(json.dumps({"prototype": str(out_dir / "index.html"), "screens": len(names), "links": len(links),
                      "flows": len(flows)}))


TEMPLATE = r"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>__TITLE__</title>
<style>
:root {
  --bg: #e9e9ec; --bar: #ffffff; --ink: #1c1c1f; --muted: #6b6b73; --line: #d9d9de;
  --btn: #f3f3f5; --btn-hover: #e7e7eb; --accent: #2f6bff; --hot: rgba(47,107,255,.85); --hot-fill: rgba(47,107,255,.12);
  color-scheme: light dark;
}
@media (prefers-color-scheme: dark) {
  :root { --bg: #18181b; --bar: #232327; --ink: #ececef; --muted: #9a9aa3; --line: #34343a;
          --btn: #2e2e33; --btn-hover: #3a3a40; --accent: #6b93ff; --hot: rgba(107,147,255,.9); --hot-fill: rgba(107,147,255,.16); }
}
* { box-sizing: border-box; }
html, body { margin: 0; height: 100%; }
body { background: var(--bg); color: var(--ink); font: 13px/1.3 -apple-system, BlinkMacSystemFont, "Segoe UI", Inter, system-ui, sans-serif;
       display: flex; flex-direction: column; overflow: hidden; }
header { display: flex; align-items: center; gap: 12px; padding: 8px 14px; background: var(--bar); border-bottom: 1px solid var(--line);
         flex-wrap: wrap; min-height: 48px; }
header h1 { font-size: 14px; font-weight: 600; margin: 0 6px 0 0; white-space: nowrap; }
select, button.ctl { font: inherit; color: var(--ink); background: var(--btn); border: 1px solid var(--line); border-radius: 7px; padding: 5px 10px; cursor: pointer; }
button.ctl:hover, select:hover { background: var(--btn-hover); }
button.ctl:disabled { opacity: .45; cursor: default; }
select:focus-visible, button.ctl:focus-visible { outline: 2px solid var(--accent); outline-offset: 1px; }
#step { color: var(--muted); min-width: 92px; font-variant-numeric: tabular-nums; }
#screenName { color: var(--muted); margin-left: auto; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; max-width: 32ch; }
.spacer { flex: 1; }
.keys { color: var(--muted); font-size: 11px; }
@media (max-width: 720px) { .keys { display: none; } }
kbd { font: 11px ui-monospace, Menlo, monospace; border: 1px solid var(--line); border-bottom-width: 2px; border-radius: 4px; padding: 0 4px; }
main { flex: 1; min-height: 0; display: grid; place-items: center; padding: 16px; }
#stage { position: relative; box-shadow: 0 6px 30px rgba(0,0,0,.18), 0 0 0 1px rgba(0,0,0,.06); background: #fff; }
#stage img { display: block; width: 100%; height: 100%; user-select: none; -webkit-user-drag: none; }
.hs { position: absolute; padding: 0; margin: 0; border: 0; background: transparent; cursor: pointer; border-radius: 3px;
      outline: 2px solid transparent; outline-offset: 0; transition: outline-color .12s, background-color .12s; }
.hs:hover, .hs:focus-visible, body.show-hs .hs, body.flash .hs { outline-color: var(--hot); background: var(--hot-fill); }
body.flash .hs { transition: none; }
.hs.next { animation: pulse 1.8s ease-in-out infinite; }
@keyframes pulse { 0%, 100% { box-shadow: 0 0 0 0 rgba(47,107,255,0); } 50% { box-shadow: 0 0 0 6px rgba(47,107,255,.35); outline-color: var(--hot); } }
@media (prefers-reduced-motion: reduce) {
  .hs { transition: none; }
  .hs.next { animation: none; outline-color: var(--hot); outline-style: dashed; }
}
footer { padding: 4px 14px 8px; color: var(--muted); font-size: 11px; text-align: center; }
#offpath { color: var(--muted); font-style: italic; }
</style>
</head>
<body>
<header>
  <h1 id="product"></h1>
  <label><span class="sr" hidden>Journey</span><select id="journey" aria-label="Journey"></select></label>
  <span id="step" aria-live="polite"></span>
  <button class="ctl" id="back" title="Back (←)">Back</button>
  <button class="ctl" id="restart" title="Restart (R)">Restart</button>
  <span class="keys"><kbd>←</kbd><kbd>→</kbd> step · <kbd>R</kbd> restart · <kbd>H</kbd> hotspots</span>
  <span id="screenName"></span>
</header>
<main id="main"><div id="stage"><img id="shot" alt=""></div></main>
<footer>__FOOTER__</footer>
<script id="data" type="application/json">__DATA__</script>
<script>
(() => {
  const D = JSON.parse(document.getElementById("data").textContent);
  const S = Object.fromEntries(D.screens.map(s => [s.name, s]));
  const $ = id => document.getElementById(id);
  const stage = $("stage"), shot = $("shot"), sel = $("journey"), main = $("main");
  // Preload every screen so navigation is instant.
  D.screens.forEach(s => { const i = new Image(); i.src = s.file; });

  $("product").textContent = D.product;
  document.title = D.product + " prototype";
  const opt = (v, t) => { const o = document.createElement("option"); o.value = v; o.textContent = t; sel.appendChild(o); };
  D.flows.forEach((f, i) => opt(String(i + 1), f.name));
  opt("0", "Free explore");

  // state: flow = 0 (free explore) or 1..n; step = index into the flow's screens, or -1 when off the journey.
  let flow = 0, step = 0, cur = D.start, history = [];
  const F = () => flow ? D.flows[flow - 1] : null;

  function writeHash() {
    const h = flow ? ("#flow=" + flow + (step >= 0 ? "&step=" + (step + 1) : "")) : "#flow=0";
    if (location.hash !== h) window.history.replaceState(null, "", h);
  }
  function show(name, push) {
    if (!S[name]) return;
    if (push && cur && cur !== name) history.push({ cur, step });
    cur = name;
    render();
  }
  function render() {
    const s = S[cur], f = F();
    shot.src = s.file; shot.alt = s.name;
    stage.dataset.w = s.width; stage.dataset.h = s.height;
    fit();
    stage.querySelectorAll(".hs").forEach(e => e.remove());
    const nextName = f && step >= 0 ? f.screens[step + 1] : null;
    D.links.forEach(l => {
      if (l.from !== cur) return;
      const b = document.createElement("button");
      b.className = "hs" + (nextName && l.to === nextName ? " next" : "");
      b.setAttribute("aria-label", l.label + " → " + l.to);
      b.title = l.label;
      Object.assign(b.style, { left: (l.bounds.x / s.width * 100) + "%", top: (l.bounds.y / s.height * 100) + "%",
                               width: (l.bounds.w / s.width * 100) + "%", height: (l.bounds.h / s.height * 100) + "%" });
      b.addEventListener("click", e => { e.stopPropagation(); follow(l); });
      stage.appendChild(b);
    });
    const st = $("step");
    if (f) st.innerHTML = step >= 0 ? ("Step " + (step + 1) + " of " + f.screens.length) : '<span id="offpath">Off journey</span>';
    else st.textContent = "Free explore";
    $("screenName").textContent = s.name;
    $("back").disabled = history.length === 0;
    sel.value = String(flow);
    writeHash();
  }
  function follow(l) {
    const f = F();
    if (l.back && history.length && history[history.length - 1].cur === l.to) { goBack(); return; }
    if (f) {
      const after = f.screens.indexOf(l.to, Math.max(step, 0) + 1);
      const idx = after >= 0 ? after : f.screens.indexOf(l.to);
      history.push({ cur, step }); step = idx; cur = l.to; render();
    } else show(l.to, true);
  }
  function goBack() {
    const h = history.pop();
    if (!h) return;
    cur = h.cur; step = h.step; render();
  }
  function startFlow(n, k) {
    flow = n >= 0 && n <= D.flows.length ? n : 0;
    history = [];
    const f = F();
    if (f) { step = Math.min(Math.max(k || 0, 0), f.screens.length - 1); cur = f.screens[step]; }
    else { step = 0; cur = D.start; }
    render();
  }
  function stepBy(d) {
    const f = F();
    if (!f) { if (d < 0) goBack(); return; }
    let k = step >= 0 ? step + d : (d > 0 ? 0 : -1);
    if (step < 0 && d < 0) { goBack(); return; }
    if (k < 0 || k >= f.screens.length) return;
    history.push({ cur, step }); step = k; cur = f.screens[k]; render();
  }
  function fit() {
    const w = +stage.dataset.w, h = +stage.dataset.h;
    const r = main.getBoundingClientRect();
    const k = Math.min((r.width - 32) / w, (r.height - 32) / h, D.scale || 2);
    stage.style.width = Math.max(1, Math.floor(w * k)) + "px";
    stage.style.height = Math.max(1, Math.floor(h * k)) + "px";
  }
  function fromHash() {
    const m = /flow=(\d+)/.exec(location.hash), n = /step=(\d+)/.exec(location.hash);
    if (m) startFlow(+m[1], n ? +n[1] - 1 : 0);
    else startFlow(D.flows.length ? 1 : 0, 0);
  }

  let flashT;
  stage.addEventListener("click", () => {
    document.body.classList.add("flash");
    clearTimeout(flashT); flashT = setTimeout(() => document.body.classList.remove("flash"), 450);
  });
  sel.addEventListener("change", () => { startFlow(+sel.value, 0); sel.blur(); });
  $("back").addEventListener("click", goBack);
  $("restart").addEventListener("click", () => startFlow(flow, 0));
  window.addEventListener("resize", fit);
  window.addEventListener("hashchange", () => {
    const m = /flow=(\d+)/.exec(location.hash), n = /step=(\d+)/.exec(location.hash);
    const want = m ? +m[1] : 0, ws = n ? +n[1] - 1 : 0;
    if (want !== flow || (flow && ws !== step)) startFlow(want, ws);
  });
  document.addEventListener("keydown", e => {
    if (e.metaKey || e.ctrlKey || e.altKey || e.target === sel) return;
    if (e.key === "ArrowRight") { stepBy(1); e.preventDefault(); }
    else if (e.key === "ArrowLeft") { stepBy(-1); e.preventDefault(); }
    else if (e.key === "r" || e.key === "R") startFlow(flow, 0);
    else if (e.key === "h" || e.key === "H") document.body.classList.toggle("show-hs");
  });
  fromHash();
})();
</script>
</body>
</html>
"""

if __name__ == "__main__":
    main()
