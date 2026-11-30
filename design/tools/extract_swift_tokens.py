"""Generic extractor for SwiftUI token files (Narada workstream 3d, coordinator 2026-11-30).

Usage: python3 -I extract_swift_tokens.py <repo> <swift source root> <token file> [<token file> ...]
Writes <repo>/design/tokens.json and <repo>/design/motion.json (sorted, deterministic).

Recognised, one declaration per line unless noted:
  static let/var NAME: CGFloat|Double|TimeInterval = n           -> dimension / number
  Color(hex: 0x..), Color(red:green:blue:), Color(srgb:g:b:), Color(white:), Color.white/.black,
  Color("Asset") (resolved from *.colorset, light and dark), Color(nsColor: .system), adaptive(light:dark:),
  a reference to another colour token, and any of these followed by .opacity(x)  -> color
  Font.system(size:weight:design:), Font.system(.style, design:, weight:), Font.style(.weight(.w))  -> typography
  Shadow(color:radius:x:y:)                                       -> shadow
  Animation .spring/.easeInOut/.easeOut/.easeIn/.linear, also inside a multi-line `var x: Animation { ... }`
Every token carries source "file:line". Values the reader cannot resolve are kept as the Swift expression.
"""

import json
import re
import sys
from pathlib import Path

repo = Path(sys.argv[1]).resolve()
swift_root = repo / sys.argv[2]
token_files = [repo / p for p in sys.argv[3:]]

# Approximate macOS system colours (light, dark). Marked as system in the output so nobody treats them as brand values.
SYSTEM = {
    "windowBackgroundColor": ("#ECECEC", "#1E1E1E"), "controlBackgroundColor": ("#FFFFFF", "#1E1E1E"),
    "labelColor": ("#000000D9", "#FFFFFFD9"), "secondaryLabelColor": ("#00000080", "#FFFFFF8C"),
    "tertiaryLabelColor": ("#00000042", "#FFFFFF40"), "separatorColor": ("#0000001A", "#FFFFFF1A"),
    "systemRed": ("#FF3B30", "#FF453A"), "systemGreen": ("#28CD41", "#32D74B"), "systemOrange": ("#FF9500", "#FF9F0A"),
    "systemBlue": ("#007AFF", "#0A84FF"), "systemYellow": ("#FFCC00", "#FFD60A"), "systemGray": ("#8E8E93", "#98989D"),
    "controlAccentColor": ("#007AFF", "#0A84FF"), "textBackgroundColor": ("#FFFFFF", "#1E1E1E"),
    "underPageBackgroundColor": ("#E5E5E5", "#282828"), "quaternaryLabelColor": ("#00000019", "#FFFFFF19"),
}
# macOS text-style point sizes and default weights.
STYLES = {"largeTitle": (26, "regular"), "title": (22, "regular"), "title2": (17, "regular"), "title3": (15, "regular"),
          "headline": (13, "bold"), "subheadline": (11, "regular"), "body": (13, "regular"), "callout": (12, "regular"),
          "footnote": (10, "regular"), "caption": (10, "regular"), "caption2": (10, "regular")}


def hx(r, g, b, a=1.0):
    s = "#" + "".join(f"{round(max(0, min(1, float(v))) * 255):02X}" for v in (r, g, b))
    return s if float(a) >= 0.999 else s + f"{round(float(a) * 255):02X}"


def with_alpha(h, a):
    base, cur = h[:7], (int(h[7:9], 16) / 255 if len(h) == 9 else 1.0)
    return hx(int(base[1:3], 16) / 255, int(base[3:5], 16) / 255, int(base[5:7], 16) / 255, cur * float(a))


def colorset(name):
    for cs in repo.rglob(f"{name}.colorset/Contents.json"):
        data = json.loads(cs.read_text(encoding="utf-8"))
        out = {}
        for c in data.get("colors", []):
            comp = c["color"]["components"]
            num = lambda v: int(v, 16) / 255 if str(v).startswith("0x") else float(v)  # noqa: E731
            val = hx(num(comp["red"]), num(comp["green"]), num(comp["blue"]), num(comp.get("alpha", 1)))
            look = next((a["value"] for a in c.get("appearances", []) if a["appearance"] == "luminosity"), "any")
            out[look] = val
        return out
    return {}


tokens: dict[str, dict] = {}
motion: dict[str, dict] = {}


def resolve_color(expr, owner):
    """Return (base, modes, note) for a colour expression, or None."""
    expr = expr.strip()
    if expr.startswith("NSColor"):
        return None
    if expr in ("Color.clear", ".clear"):
        return "#00000000", {}, None
    if m := re.fullmatch(r"isHighContrast \? (.+?) : (.+)", expr):
        hi, lo = resolve_color(m.group(1), owner), resolve_color(m.group(2), owner)
        if lo:
            modes = dict(lo[1])
            if hi:
                modes["highContrast"] = hi[0]
            return lo[0], modes, "high-contrast variant as a mode"
        return None
    for ident in set(re.findall(r"\b([a-z]\w*)\b", expr)):
        num = tokens.get(f"{owner}.{ident}")
        if num and num["$type"] in ("dimension", "number") and re.fullmatch(r"[\d.]+(pt)?", num["$value"]):
            expr = re.sub(rf"\b{ident}\b", num["$value"].removesuffix("pt"), expr)
    op = re.search(r"\.opacity\(([\d.]+)\)\s*$", expr)
    if op:
        inner = resolve_color(expr[: op.start()], owner)
        if not inner:
            return None
        base, modes, note = inner
        return with_alpha(base, op.group(1)), {k: with_alpha(v, op.group(1)) for k, v in modes.items()}, note
    if m := re.fullmatch(r"Color\(hex: 0x([0-9A-Fa-f]{6})\)", expr):
        return "#" + m.group(1).upper(), {}, None
    if m := re.fullmatch(r"Color\((?:red|srgb): ([\d.]+), (?:green|g): ([\d.]+), (?:blue|b): ([\d.]+)\)", expr):
        return hx(*m.groups()), {}, None
    if m := re.fullmatch(r"Color\(white: ([\d.]+)\)", expr):
        return hx(m.group(1), m.group(1), m.group(1)), {}, None
    if m := re.fullmatch(r"(?:Color)?\.?(white|black)", expr):
        return ("#FFFFFF" if m.group(1) == "white" else "#000000"), {}, None
    if m := re.fullmatch(r'adaptive\(light: "(#[0-9A-Fa-f]{6})", dark: "(#[0-9A-Fa-f]{6})"\)', expr):
        return m.group(2).upper(), {"light": m.group(1).upper()}, None
    if m := re.fullmatch(r'Color\("(\w+)"\)', expr):
        cs = colorset(m.group(1))
        if cs:
            dark = cs.get("dark", cs.get("any"))
            modes = {"light": cs["light"]} if "light" in cs else {}
            return dark, modes, f"asset {m.group(1)}"
        return None
    if m := re.fullmatch(r"Color\(nsColor: \.(\w+)\)", expr):
        if m.group(1) in SYSTEM:
            light, dark = SYSTEM[m.group(1)]
            return dark, {"light": light}, f"macOS system colour {m.group(1)} (approximate)"
        return None
    if re.fullmatch(r"\w+", expr):
        for key in (f"{owner}.{expr}", *[k for k in tokens if k.endswith("." + expr)]):
            t = tokens.get(key)
            if t and t["$type"] == "color":
                return t["$value"], dict(t.get("$extensions", {}).get("modes", {})), f"alias of {key}"
    return None


def font(expr):
    if m := re.search(r"Font\.system\(size: ([\d.]+)(?:, weight: \.(\w+))?(?:, design: \.(\w+))?\)", expr):
        return {"fontSize": f"{m.group(1)}pt", "fontWeight": m.group(2) or "regular", "fontFamily": m.group(3) or "system"}
    if m := re.search(r"Font\.system\(\.(\w+)(?:, design: \.(\w+))?(?:, weight: \.(\w+))?\)", expr):
        size, weight = STYLES.get(m.group(1), (13, "regular"))
        return {"fontSize": f"{size}pt", "fontWeight": m.group(3) or weight, "fontFamily": m.group(2) or "system",
                "textStyle": m.group(1)}
    if m := re.fullmatch(r"(?:Font)?\.(\w+)(?:\.weight\(\.(\w+)\))?", expr.strip()):
        if m.group(1) in STYLES:
            size, weight = STYLES[m.group(1)]
            return {"fontSize": f"{size}pt", "fontWeight": m.group(2) or weight, "fontFamily": "system",
                    "textStyle": m.group(1)}
    return None


def animation(expr):
    e = re.sub(r"\s*\*\s*\w+", "", expr)  # drop "* scale"
    if m := re.search(r"\.spring\(response: ([\d.]+), dampingFraction: ([\d.]+)\)", e):
        return {"easing": "spring", "response": f"{m.group(1)}s", "dampingFraction": m.group(2),
                "duration": f"{m.group(1)}s"}
    if m := re.search(r"\.(spring|snappy|smooth|bouncy)\(duration: ([\d.]+)(?:, (?:extraBounce|bounce): ([\d.-]+))?\)", e):
        return {"easing": m.group(1), "duration": f"{m.group(2)}s", "bounce": m.group(3) or "0"}
    if m := re.search(r"\.(easeInOut|easeOut|easeIn|linear)\(duration: ([\d.]+)\)", e):
        out = {"easing": m.group(1), "duration": f"{m.group(2)}s"}
        if "repeatForever" in e:
            out["repeat"] = "forever"
        return out
    if m := re.search(r"\.(snappy|smooth|bouncy|easeInOut|easeOut|default)\b", e):
        return {"easing": m.group(1)}
    return None


for tf in token_files:
    rel = tf.relative_to(repo).as_posix()
    lines = tf.read_text(encoding="utf-8").splitlines()
    scope, stack, depth = [], [], 0
    for no, raw in enumerate(lines, 1):
        line = raw.split("//")[0].rstrip()
        if m := re.match(r"\s*(?:public\s+|private\s+)?(?:enum|struct|extension)\s+([A-Za-z0-9_]+)", line):
            scope.append(m.group(1))
            stack.append(depth)
        depth += line.count("{") - line.count("}")
        while stack and depth <= stack[-1] and "}" in line:
            scope.pop()
            stack.pop()
        owner = ".".join(scope) if scope else "Global"
        src = f"{rel}:{no}"
        d = re.match(r"\s*(?:public\s+)?(?:nonisolated\(unsafe\)\s+)?static (?:let|var) (\w+)(?:\s*:\s*([\w.]+))?\s*(=|\{)\s*(.*)$", line)
        if not d:
            continue
        name, typ, how, rest = d.groups()
        key = f"{owner}.{name}"
        expr = rest.rstrip("}").strip() if how == "{" else rest.strip()
        if how == "{" and not expr:  # multi-line body: take the first return or expression line
            body, bd = [], 1
            for nxt in lines[no: no + 20]:
                code = nxt.split("//")[0].strip()
                body.append(code)
                bd += code.count("{") - code.count("}")
                if bd <= 0:
                    break
            ret = [b for b in body if b.startswith("return ")]
            expr = ret[-1][7:] if ret else (body[0] if body else "")
        if typ in ("CGFloat", "Double", "TimeInterval") or (typ is None and re.fullmatch(r"[\d.]+", expr)):
            if re.fullmatch(r"[\d.]+", expr):
                unit = "s" if typ == "TimeInterval" or "uration" in name else ("" if typ == "Double" else "pt")
                tokens[key] = {"$type": "dimension" if unit == "pt" else "number", "$value": f"{expr}{unit}", "source": src}
            continue
        if typ == "Animation" or expr.startswith(("Animation.", ".spring", ".easeInOut", ".easeOut")):
            a = animation(expr)
            if a:
                motion[key] = {"$type": "transition", "$value": " ".join(expr.split()), **a, "source": src}
            continue
        if "Font" in (typ or "") or expr.startswith(("Font.", ".system(")) or (owner.endswith(("Typography", "Font", "Type")) and font(expr)):
            f = font(expr)
            if f:
                tokens[key] = {"$type": "typography", "$value": f, "source": src}
            continue
        if m := re.search(r"Shadow\(color: (.+?), radius: ([\d.]+),\s*x: ([\d.-]+), y: ([\d.-]+)\)", expr):
            c = resolve_color(m.group(1).replace(".black", "Color.black").replace("ColorColor", "Color"), owner)
            tokens[key] = {"$type": "shadow", "$value": {"color": c[0] if c else m.group(1), "blur": f"{m.group(2)}pt",
                                                          "offsetX": f"{m.group(3)}pt", "offsetY": f"{m.group(4)}pt"},
                           "source": src}
            continue
        if typ in ("NSColor", "Bool") or expr.startswith(("NSColor", "NSWorkspace")):
            continue  # AppKit mirrors of the SwiftUI colours, and runtime flags
        if typ in (None, "Color") or "Color" in expr:
            c = resolve_color(expr, owner)
            if c:
                base, modes, note = c
                tok = {"$type": "color", "$value": base, "source": src}
                if modes:
                    tok["$extensions"] = {"modes": modes}
                if note:
                    tok["note"] = note
                tokens[key] = tok
            elif "Color" in expr or typ == "Color":
                tokens[key] = {"$type": "color", "$value": " ".join(expr.split()), "source": src,
                               "note": "unresolved Swift expression"}

reduced = []
for f in sorted(swift_root.rglob("*.swift")):
    if ".build" in f.parts:
        continue
    for no, l in enumerate(f.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
        if re.search(r"accessibilityReduceMotion|reduceMotion|ReduceMotion", l):
            reduced.append(f"{f.relative_to(repo).as_posix()}:{no}")

design = repo / "design"
design.mkdir(exist_ok=True)
(design / "tokens.json").write_text(json.dumps({
    "$description": "Design tokens extracted from SwiftUI sources. Dark is the base value; light is a mode.",
    "$schema": "https://design-tokens.github.io/community-group/format/",
    "tokens": tokens}, indent=2, sort_keys=True) + "\n", encoding="utf-8")
(design / "motion.json").write_text(json.dumps({
    "$description": "SwiftUI animation tokens and every reduce-motion check in the app sources.",
    "keyframes": {}, "motion_tokens": motion, "reduced_motion_sources": reduced}, indent=2, sort_keys=True) + "\n",
    encoding="utf-8")
kinds: dict[str, int] = {}
for t in tokens.values():
    kinds[t["$type"]] = kinds.get(t["$type"], 0) + 1
print(json.dumps({"tokens": kinds, "motion": len(motion), "reduced_motion_sources": len(reduced)}))
