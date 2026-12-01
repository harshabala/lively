"""Build the full Lively design file: design/lively.fig with Tokens, Motion, Components, States, Screens and Flows.

Usage: python3 -I design/tools/build_full_fig.py <repo>
Requires the openpencil CLI (0.17.0) and macOS `sips`. Run design/tools/render_swift.sh first so design/renders/ holds
the offscreen renders of the real SwiftUI views; frames without a render are drawn from code.

Steps
  1. extract_swift_tokens.py  -> design/tokens.json, design/motion.json (from LivelyBrand.swift)
  2. build_fig.py             -> Tokens and Motion pages and the "Lively / Colour" (dark base, light mode) and
                                 "Lively / Dimension" variable collections
  3. motion additions         -> the view-level animations the extractor cannot see (design/motion-extra.json)
  4. full_fig.js              -> Components, States, Screens and Flows pages, bound to the variables
  5. writes design/component-map.json (component sets, variants and screen frames -> node id -> source file)
"""

import base64
import json
import subprocess
import sys
import tempfile
from pathlib import Path

repo = Path(sys.argv[1]).resolve()
design = repo / "design"
tools = design / "tools"
renders = design / "renders"
fig = design / "lively.fig"


def run(*args, **kw):
    res = subprocess.run(list(args), capture_output=True, text=True, **kw)
    if res.returncode:
        print(res.stdout[-2000:], res.stderr[-4000:], file=sys.stderr)
        sys.exit(res.returncode)
    return res.stdout


# 1-2. tokens, motion, Tokens and Motion pages
run(sys.executable, "-I", str(tools / "extract_swift_tokens.py"), str(repo), "Sources", "Sources/Lively/UI/LivelyBrand.swift")
cfg = json.loads((design / "fig.json").read_text(encoding="utf-8"))
if cfg.get("screens") or cfg.get("states"):
    sys.exit("design/fig.json: keep screens and states empty; this script builds those pages")
print(run(sys.executable, "-I", str(tools / "build_fig.py"), str(repo)).strip()[-300:])

# SF Symbol (as used in the code) -> Lucide icon drawn in its place
ICONS = {
    "display": "monitor", "display.2": "monitor-smartphone", "gearshape": "settings", "pause.fill": "pause", "play.fill": "play",
    "film": "film", "sun.max.fill": "sun", "moon.stars.fill": "moon-star", "arrow.down.circle.fill": "circle-arrow-down",
    "xmark": "x", "xmark.circle.fill": "circle-x", "trash": "trash-2", "speaker.slash.fill": "volume-x", "speaker.wave.2.fill": "volume-2",
    "checkmark.circle.fill": "circle-check", "checkmark": "check", "exclamationmark.triangle": "triangle-alert",
    "exclamationmark.triangle.fill": "triangle-alert", "rectangle.on.rectangle": "copy", "lightbulb.fill": "lightbulb",
    "sparkles.rectangle.stack": "layers", "chevron.right": "chevron-right", "chevron.up": "chevron-up", "chevron.down": "chevron-down",
    "chevron.up.chevron.down": "chevrons-up-down", "photo": "image", "menubar.rectangle": "panel-top", "play.tv.fill": "tv",
    "thermometer.medium": "thermometer", "battery.0percent": "battery-warning", "battery.25": "battery-low",
    "pause.circle.fill": "circle-pause", "plus": "plus", "square.stack.3d.up": "layers-3", "play.circle.fill": "circle-play",
    "trash.circle.fill": "trash-2", "text.alignleft": "text", "arrow.down.to.line": "arrow-down-to-line", "play.circle": "circle-play",
    "rectangle.3.group": "layout-grid", "doc.text": "file-text", "info.circle": "info",
    "chevron.left.forwardslash.chevron.right": "code", "exclamationmark.bubble": "message-circle-warning", "hand.raised": "hand",
    "arrow.up.right": "arrow-up-right",
}


def png_b64(src: Path, tmp: Path, max_px: int) -> tuple[str, int, int]:
    dst = tmp / (src.stem + ".png")
    run("sips", "-s", "format", "png", "-Z", str(max_px), str(src), "--out", str(dst))
    info = run("sips", "-g", "pixelWidth", "-g", "pixelHeight", str(dst)).split()
    w, h = int(info[info.index("pixelWidth:") + 1]), int(info[info.index("pixelHeight:") + 1])
    return base64.b64encode(dst.read_bytes()).decode(), w, h


with tempfile.TemporaryDirectory() as t:
    tmp = Path(t)
    images, render_size = {}, {}
    # Renders are 2x; embed them at 1x (the frame's point size).
    for png in sorted(renders.glob("*.png")):
        if png.name.startswith("fixture-clip-"):
            name = png.stem[len("fixture-clip-"):].replace("-", " ").title()
            images[f"clip:{name}"] = png_b64(png, tmp, 480)[0]
            continue
        info = run("sips", "-g", "pixelWidth", "-g", "pixelHeight", str(png)).split()
        w, h = int(info[info.index("pixelWidth:") + 1]), int(info[info.index("pixelHeight:") + 1])
        stem = png.name[: -len(".png")]                      # e.g. screen-displays-empty.light
        b64, _, _ = png_b64(png, tmp, max(w, h) // 2)
        images[f"render:{stem}"] = b64
        render_size[stem.rsplit(".", 1)[0]] = {"w": w // 2, "h": h // 2}
    icon_png = tmp / "appicon.png"
    run("sips", "-s", "format", "png", "-Z", "128", str(repo / "AppIcon.icns"), "--out", str(icon_png))
    images["appicon"] = base64.b64encode(icon_png.read_bytes()).decode()

    flows = json.loads((design / "flows.json").read_text(encoding="utf-8"))
    data = {"icons": ICONS, "images": images, "renderSize": render_size, "flows": flows["flows"], "links": flows["links"],
            "motionExtra": json.loads((design / "motion-extra.json").read_text(encoding="utf-8"))}
    js = (tools / "full_fig.js").read_text(encoding="utf-8").replace("__DATA__", json.dumps(data))
    motion_js = (tools / "motion_extra.js").read_text(encoding="utf-8").replace("__DATA__", json.dumps(data["motionExtra"]))
    print(run("openpencil", "eval", str(fig), "-w", "--stdin", input=motion_js).strip()[-300:])
    out = run("openpencil", "eval", str(fig), "-w", "--stdin", input=js)

start = out.find("{")
result = json.loads(out[start: out.rfind("}") + 1])
cmap = result.pop("map")
cmap["generatedBy"] = "design/tools/build_full_fig.py"
cmap["fig"] = "design/lively.fig"
(design / "component-map.json").write_text(json.dumps(cmap, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
print(json.dumps(result, indent=1))
