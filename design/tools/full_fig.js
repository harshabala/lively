// Lively full design system: Components, States, Screens and Flows pages.
// Run by design/tools/build_full_fig.py through `openpencil eval <fig> -w --stdin` after build_fig.py has made the
// Tokens and Motion pages and the variables. __DATA__ is injected by the Python script (renders, app icon, icons).
// Every component's description names its SwiftUI source. Colours, radii, paddings, gaps and font sizes are bound to
// the "Lively / Colour" and "Lively / Dimension" variables, so a token change reaches components, states and screens.

const DATA = __DATA__;
const UI = "Sources/Lively/UI/";

// ---------------------------------------------------------------- fonts
const FONT = { Regular: "Regular", Medium: "Medium", "Semi Bold": "Semi Bold", Bold: "Bold", Light: "Light" };
for (const s of Object.values(FONT)) await figma.loadFontAsync({ family: "Inter", style: s }).catch(() => { FONT[s] = "Regular"; });
let MONO = { family: "JetBrains Mono", style: "Medium" };
try { await figma.loadFontAsync(MONO); } catch (_) {
  MONO = { family: "Roboto Mono", style: "Medium" };
  try { await figma.loadFontAsync(MONO); } catch (_) { MONO = { family: "Inter", style: "Medium" }; }
}

// ---------------------------------------------------------------- variables
const cols = figma.variables.getLocalVariableCollections();
const colorCol = cols.find(c => c.name === "Lively / Colour");
const dimCol = cols.find(c => c.name === "Lively / Dimension");
const MODE = { dark: colorCol.modes[0].modeId, light: colorCol.modes[1].modeId };
const allVars = () => figma.variables.getLocalVariables();
const VAR = {};
for (const v of allVars()) VAR[v.name] = v;
const hexc = h => ({ r: parseInt(h.slice(1, 3), 16) / 255, g: parseInt(h.slice(3, 5), 16) / 255, b: parseInt(h.slice(5, 7), 16) / 255,
  a: h.length > 7 ? parseInt(h.slice(7, 9), 16) / 255 : 1 });
// System colours the views use directly (not LivelyBrand tokens). Listed as design findings in the README.
const SYSTEM = {
  "System/systemOrange": ["#FF9F0A", "#FF9500", "Color(nsColor: .systemOrange): SettingsContainerView.swift:253, ScreenCardView.swift:247, 278, 838, LoggerView.swift:189"],
  "System/textBackgroundColor": ["#1E1E1E", "#FFFFFF", "Color(nsColor: .textBackgroundColor): ScreenSetupPreviewView.swift:21"],
  "System/white": ["#FFFFFF", "#FFFFFF", ".white literal: ScreenCardView.swift:781, 799, ScreenSetupPreviewView.swift:181, LibraryView.swift:329"],
  "System/black": ["#000000", "#000000", "Color.black.opacity(0.28) scrim: SettingsContainerView.swift:62"],
  "System/accent": ["#0A84FF", "#007AFF", "controlAccentColor: default button in system alerts and panels (AppKit)"],
};
for (const [name, [dark, light, src]] of Object.entries(SYSTEM)) {
  if (VAR[name]) continue;
  const v = figma.variables.createVariable(name, colorCol, "COLOR");
  v.setValueForMode(MODE.dark, hexc(dark)); v.setValueForMode(MODE.light, hexc(light));
  v.description = `not a LivelyBrand token · ${src}`;
  VAR[name] = v;
}
// Font sizes from LivelyBrand.Typography (macOS text-style sizes) as FLOAT variables, bound to every text layer.
const TYPE = {
  nav: [13, "Bold", 55], title: [15, "Semi Bold", 57], section: [13, "Semi Bold", 59], body: [13, "Regular", 60],
  caption: [12, "Medium", 61], footnote: [10, "Regular", 62], mono: [10, "Medium", 63], badge: [10, "Bold", 64],
  iconSmall: [15, "Medium", 65], iconControl: [13, "Medium", 66], iconLarge: [26, "Light", 67],
};
for (const [k, [size, , line]] of Object.entries(TYPE)) {
  const name = `LivelyBrand/Typography/${k}/size`;
  if (VAR[name]) continue;
  const v = figma.variables.createVariable(name, dimCol, "FLOAT");
  v.setValueForMode(dimCol.modes[0].modeId, size);
  v.description = `source ${UI}LivelyBrand.swift:${line}`;
  VAR[name] = v;
}
const C = n => VAR[n] || VAR[`LivelyBrand/${n}`];
const SP = { tiny: 3, xs: 4, xxs: 6, sm: 8, md: 12, lg: 16, xl: 24, controlMin: 32 };
const RAD = { sm: 6, navItem: 8, md: 10, lg: 14, full: 9999 };
const spVar = k => VAR[`LivelyBrand/Spacing/${k}`];
const radVar = k => VAR[`LivelyBrand/Radius/${k}`];

function paint(colorName, opacity = 1) {
  const v = C(colorName);
  const p = { type: "SOLID", color: { r: 0.5, g: 0.5, b: 0.5 }, opacity };
  return v ? figma.variables.setBoundVariableForPaint(p, "color", v) : p;
}

// OpenPencil 0.17 resets a bound paint's opacity to 1 on the first assignment; assigning a copy again keeps it.
function setP(node, prop, paints) {
  node[prop] = paints;
  if (paints.some(p => p.opacity !== undefined && p.opacity !== 1)) {
    const copy = JSON.parse(JSON.stringify(node[prop]));
    paints.forEach((p, i) => { if (copy[i] && p.opacity !== undefined) copy[i].opacity = p.opacity; });
    node[prop] = copy;
  }
}

// OpenPencil 0.17 also drops paint opacity when it creates an instance; copy it back from the main component.
function syncOpacity(a, b) {
  for (const prop of ["fills", "strokes"]) {
    const pa = a[prop], pb = b[prop];
    if (!Array.isArray(pa) || !Array.isArray(pb) || pa.length !== pb.length) continue;
    if (pa.some((p, i) => Math.abs((p.opacity ?? 1) - (pb[i].opacity ?? 1)) > 0.001)) {
      const copy = JSON.parse(JSON.stringify(pa));
      copy.forEach((p, i) => { p.opacity = pb[i].opacity ?? 1; });
      a[prop] = copy;
    }
  }
  const ka = a.children || [], kb = b.children || [];
  for (let i = 0; i < Math.min(ka.length, kb.length); i++) syncOpacity(ka[i], kb[i]);
}
// Setting a variable mode re-resolves descendant paints and drops their opacity too: snapshot, set, restore.
function applyMode(frame, mode) {
  const snap = [];
  const walk = n => { for (const prop of ["fills", "strokes"]) { const ps = n[prop]; if (Array.isArray(ps) && ps.some(p => (p.opacity ?? 1) !== 1)) snap.push([n, prop, ps.map(p => p.opacity ?? 1)]); }
    for (const c of n.children || []) walk(c); };
  walk(frame);
  frame.setExplicitVariableModeForCollection(colorCol, MODE[mode]);
  for (const [n, prop, ops] of snap) { const copy = JSON.parse(JSON.stringify(n[prop])); copy.forEach((p, i) => { p.opacity = ops[i]; }); n[prop] = copy; }
}
function instanceOf(comp) { const i = comp.createInstance(); syncOpacity(i, comp); return i; }

// ---------------------------------------------------------------- node helpers
// F(name, o): an auto-layout frame. o.dir "H" | "V" | null; o.pad [t, r, b, l] or [v, h] or n, values are numbers or
// spacing token keys ("md"); o.gap number or key; o.r number or radius key; o.fill/o.stroke [colour, opacity, weight];
// o.w / o.h fixed sizes; o.fillW / o.fillH stretch in an auto-layout parent; o.align (counter) / o.justify (primary).
function bindNum(node, field, val, kind) {
  if (typeof val === "string") {
    const v = kind === "r" ? radVar(val) : spVar(val);
    const num = kind === "r" ? RAD[val] : SP[val];
    node[field] = num;
    if (v) { try { node.setBoundVariable(field, v); } catch (_) {} }
  } else if (val !== undefined) node[field] = val;
}
function F(name, o = {}, kids = []) {
  const f = figma.createFrame();
  f.name = name;
  setP(f, "fills", o.fill ? [paint(o.fill[0], o.fill[1] ?? 1)] : []);
  if (o.dir) {
    f.layoutMode = o.dir === "H" ? "HORIZONTAL" : "VERTICAL";
    f.primaryAxisSizingMode = "AUTO"; f.counterAxisSizingMode = "AUTO";
    let p = o.pad ?? 0; if (!Array.isArray(p)) p = [p, p, p, p]; else if (p.length === 2) p = [p[0], p[1], p[0], p[1]];
    bindNum(f, "paddingTop", p[0]); bindNum(f, "paddingRight", p[1]); bindNum(f, "paddingBottom", p[2]); bindNum(f, "paddingLeft", p[3]);
    bindNum(f, "itemSpacing", o.gap ?? 0);
    f.counterAxisAlignItems = o.align || "MIN";
    f.primaryAxisAlignItems = o.justify || "MIN";
  }
  if (o.stroke) { setP(f, "strokes", [paint(o.stroke[0], o.stroke[1] ?? 1)]); f.strokeWeight = o.stroke[2] ?? 1; f.strokeAlign = o.strokeAlign || "INSIDE";
    if (o.dash) f.dashPattern = o.dash; }
  if (o.r !== undefined) {
    if (typeof o.r === "string") { for (const k of ["topLeftRadius", "topRightRadius", "bottomLeftRadius", "bottomRightRadius"]) bindNum(f, k, o.r, "r"); }
    else f.cornerRadius = o.r;
  }
  f.clipsContent = !!o.clip;
  if (o.opacity !== undefined) f.opacity = o.opacity;
  if (o.effects) f.effects = o.effects;
  for (const k of kids) if (k) f.appendChild(k);
  if (o.w !== undefined || o.h !== undefined) {
    f.resize(o.w ?? Math.max(1, f.width), o.h ?? Math.max(1, f.height));
    if (o.dir) {
      const horiz = o.dir === "H";
      if (o.w !== undefined) { if (horiz) f.primaryAxisSizingMode = "FIXED"; else f.counterAxisSizingMode = "FIXED"; }
      if (o.h !== undefined) { if (horiz) f.counterAxisSizingMode = "FIXED"; else f.primaryAxisSizingMode = "FIXED"; }
    }
  }
  return f;
}
// Call after the node is in an auto-layout parent.
// grow() and wrapFill() may be called before the node has a parent; they are then applied by settle() once it does.
function grow(n, w = true, h = false) {
  if (!n.parent || n.parent.type === "PAGE") { n.setPluginData("grow", `${w ? "w" : ""}${h ? "h" : ""}`); return n; }
  try { if (w) n.layoutSizingHorizontal = "FILL"; if (h) n.layoutSizingVertical = "FILL"; }
  catch (e) { MISSING.layout.push(`grow ${n.name} in ${n.parent && n.parent.name}: ${new Error().stack.split("\n").slice(2, 4).join(" | ")}`); }
  return n;
}
function settle(root) {
  const todo = root.findAll ? root.findAll(n => n.getPluginData("grow") || n.getPluginData("wrap")) : [];
  for (const n of todo) {
    const g = n.getPluginData("grow"), w = n.getPluginData("wrap");
    try {
      if (w) { n.textAutoResize = "HEIGHT"; n.layoutSizingHorizontal = "FILL"; }
      if (g.includes("w")) n.layoutSizingHorizontal = "FILL";
      if (g.includes("h")) n.layoutSizingVertical = "FILL";
    } catch (e) { MISSING.layout.push(`${n.name}: ${e}`); }
    n.setPluginData("grow", ""); n.setPluginData("wrap", "");
  }
}
const MISSING = { icons: [], layout: [] };
function spacer() { const s = F("Spacer", { dir: "H" }); s.resize(1, 1); return s; }
function addSpacer(parent) { const s = spacer(); parent.appendChild(s); s.layoutGrow = 1; return s; }
function abs(n, x, y) { n.layoutPositioning = "ABSOLUTE"; n.x = x; n.y = y; return n; }
function R(name, w, h, fill, r) {
  const n = figma.createRectangle(); n.name = name; n.resize(Math.max(0.01, w), Math.max(0.01, h));
  setP(n, "fills", fill ? [paint(fill[0], fill[1] ?? 1)] : []);
  if (r !== undefined) { if (typeof r === "string") for (const k of ["topLeftRadius", "topRightRadius", "bottomLeftRadius", "bottomRightRadius"]) bindNum(n, k, r, "r"); else n.cornerRadius = r; }
  return n;
}
function E(name, d, fill) { const n = figma.createEllipse(); n.name = name; n.resize(d, d); setP(n, "fills", fill ? [paint(fill[0], fill[1] ?? 1)] : []); return n; }
// T(text, style, colour, o): style is a LivelyBrand.Typography key; o.weight overrides the Inter style; o.w wraps.
function T(chars, style = "body", color = "foreground", o = {}) {
  const t = figma.createText();
  const [size, weight] = TYPE[style];
  t.fontName = style === "mono" ? MONO : { family: "Inter", style: FONT[o.weight || weight] || "Regular" };
  t.characters = String(chars);
  t.fontSize = o.size || size;
  const v = VAR[`LivelyBrand/Typography/${style}/size`];
  if (v && !o.size) { try { t.setBoundVariable("fontSize", v); } catch (_) {} }
  if (o.literal) t.fills = [{ type: "SOLID", color: hexc(o.literal), opacity: 1 }];  // page annotations, not product UI
  else setP(t, "fills", [paint(color, o.opacity ?? 1)]);
  t.name = o.name || "Label";
  if (o.align) t.textAlignHorizontal = o.align;
  if (o.w) { t.textAutoResize = "HEIGHT"; t.resize(o.w, t.height); }
  if (o.lines) { t.maxLines = o.lines; t.textTruncation = "ENDING"; }
  return t;
}
function wrapFill(t) { t.setPluginData("wrap", "1"); return t; }
function shadow(color, opacity, radius, y) {
  const e = { type: "DROP_SHADOW", color: { r: 0, g: 0, b: 0, a: opacity }, offset: { x: 0, y }, radius, spread: 0, visible: true, blendMode: "NORMAL" };
  const v = C(color);
  if (v) { try { return figma.variables.setBoundVariableForEffect(e, "color", v); } catch (_) {} }
  return e;
}

// ---------------------------------------------------------------- icons (SF Symbol name -> Lucide drawing)
const ICON = DATA.icons;
const iconCache = {};
async function prefetchIcons(sizes) {
  for (const s of sizes) {
    const map = await figma.icons.icons([...new Set(Object.values(ICON))].map(n => `lucide:${n}`), s);
    for (const [k, v] of map) iconCache[`${k}@${s}`] = v;
  }
}
await prefetchIcons([10, 12, 13, 14, 15, 16, 18, 20, 24, 26, 32]);
function I(sf, size = 16, color = "foreground", opacity = 1) {
  const f = F(`Icon / ${sf}`, {}); f.resize(size, size); f.fills = [];
  const data = iconCache[`lucide:${ICON[sf]}@${size}`];
  if (!data) { if (!MISSING.icons.includes(sf)) MISSING.icons.push(sf); f.appendChild(R("missing icon", size, size, [color, 0.3], 3)); return f; }
  for (const p of data.paths) {
    const v = figma.createVector(); v.name = "Path";
    v.vectorNetwork = p.vectorNetwork;
    const stroke = (p.tint || []).includes("stroke") || (p.strokes || []).length;
    if (stroke) {
      setP(v, "strokes", [paint(color, opacity)]); v.fills = [];
      v.strokeWeight = (p.strokes?.[0]?.weight) || size / 12; v.strokeCap = "ROUND"; v.strokeJoin = "ROUND";
    } else { setP(v, "fills", [paint(color, opacity)]); v.strokes = []; }
    f.appendChild(v);
    const xs = p.vectorNetwork.vertices.map(q => q.x), ys = p.vectorNetwork.vertices.map(q => q.y);
    v.x = Math.min(...xs); v.y = Math.min(...ys);
  }
  f.clipsContent = false;
  return f;
}

// ---------------------------------------------------------------- images
const IMG = {};
function imageHash(key) {
  if (IMG[key]) return IMG[key];
  const b64 = DATA.images[key];
  if (!b64) return null;
  IMG[key] = figma.createImage(figma.base64Decode(b64)).hash;
  return IMG[key];
}
function imageRect(name, key, w, h, r, mode = "FILL") {
  const n = R(name, w, h, null, r);
  const hash = imageHash(key);
  setP(n, "fills", hash ? [{ type: "IMAGE", imageHash: hash, scaleMode: mode }] : [paint("controlFill")]);
  return n;
}

// ---------------------------------------------------------------- component registry
const PAGE = {};
function page(name) {
  let p = figma.root.children.find(q => q.name === name);
  if (p) { for (const c of [...p.children]) c.remove(); } else { p = figma.createPage(); p.name = name; }
  PAGE[name] = p; return p;
}
for (const old of ["States", "Screens", "Components", "Flows"]) { const p = figma.root.children.find(q => q.name === old); if (p) p.remove(); }
const compPage = page("Components");
const SETS = {};   // name -> { set, variants: { "k=v, ...": component }, source, order }
const MAP = { components: [], screens: [] };
let setY = 220;
// variants(name, source, [[props, build(c)], ...]): builds one COMPONENT per props object (build fills it), combines
// them into a COMPONENT_SET named `name`, lays the set out with wrap, and records it.
function variants(name, source, list, o = {}) {
  const comps = [];
  for (const [props, build] of list) {
    const c = figma.createComponent();
    c.name = Object.entries(props).map(([k, v]) => `${k}=${v}`).join(", ");
    c.fills = [];
    build(c);
    settle(c);
    c.description = `${name} · ${c.name} · source ${source}`;
    compPage.appendChild(c);
    comps.push([props, c]);
  }
  const set = figma.combineAsVariants(comps.map(x => x[1]), compPage);
  set.name = name;
  set.description = `source ${source}` + (o.note ? ` · ${o.note}` : "");
  set.layoutMode = "HORIZONTAL"; set.layoutWrap = "WRAP";
  set.itemSpacing = 24; set.counterAxisSpacing = 24;
  for (const k of ["paddingTop", "paddingRight", "paddingBottom", "paddingLeft"]) set[k] = 24;
  set.primaryAxisSizingMode = "FIXED";
  set.resize(o.width || 1500, 100);
  set.counterAxisSizingMode = "AUTO";
  set.counterAxisAlignItems = "MIN";
  setP(set, "fills", [paint("background")]);
  setP(set, "strokes", [paint("border")]); set.strokeWeight = 1; set.cornerRadius = 12;
  set.x = 48; set.y = setY + 44;
  const label = T(name, "title", "foreground", { name: `Label / ${name}`, size: 20, literal: "#1D1D1F" });
  label.x = 48; label.y = setY; compPage.appendChild(label);
  const src = T(`${source}${o.note ? "  ·  " + o.note : ""}`, "footnote", "mutedForeground", { name: `Source / ${name}`, size: 12, literal: "#6E6E73" });
  src.x = 48; src.y = setY + 24; compPage.appendChild(src);
  setY = set.y + set.height + 56;
  const vmap = {};
  for (const [props, c] of comps) vmap[c.name] = c;
  SETS[name] = { set, variants: vmap, source, list: comps.map(x => x[0]), note: o.note };
  MAP.components.push({ name, id: set.id, type: "COMPONENT_SET", source, variants: comps.map(([p, c]) => ({ name: c.name, id: c.id })) });
  return set;
}
// inst(setName, props, o): an instance of the variant matching props (missing keys take the first variant's value).
// o.name renames the instance (flows.json hotspots use these names); o.text {layerName: "text"} overrides text.
function inst(name, props = {}, o = {}) {
  const s = SETS[name];
  if (!s) throw new Error(`no component set ${name}`);
  const full = { ...s.list[0], ...props };
  const key = Object.entries(full).map(([k, v]) => `${k}=${v}`).join(", ");
  const c = s.variants[key];
  if (!c) throw new Error(`no variant ${key} in ${name}`);
  const i = instanceOf(c);
  i.name = o.name || name;
  if (o.text) for (const [layer, val] of Object.entries(o.text)) {
    const t = i.findOne(n => n.type === "TEXT" && n.name === layer);
    if (t) t.characters = String(val);
  }
  if (o.hide) for (const layer of o.hide) { const n = i.findOne(x => x.name === layer); if (n) n.visible = false; }
  return i;
}
const states = (arr, build) => arr.map(s => [{ State: s }, c => build(c, s)]);

// ================================================================ COMPONENTS
const hdr = T("Components", "title", "foreground", { name: "Title", size: 32, literal: "#1D1D1F" }); hdr.x = 48; hdr.y = 48; compPage.appendChild(hdr);
const sub = T("Every reusable SwiftUI piece in Lively as a component set: one variant per variant and state the code supports. " +
  "Fills, strokes, radii, paddings, gaps and font sizes are bound to the Lively variables. Each set's description names its source. " +
  "Icons are Lucide stand-ins named after the SF Symbol the code uses (Icon / <sf symbol>); type is Inter standing in for SF Pro.",
  "body", "mutedForeground", { name: "Subtitle", size: 14, w: 1400, literal: "#6E6E73" });
sub.x = 48; sub.y = 100; compPage.appendChild(sub);

// focus ring: LivelyFocusRing draws a 2 pt primary stroke at 55 % (FocusChrome.swift:13-20)
const focusRing = n => { setP(n, "strokes", [paint("primary", 0.55)]); n.strokeWeight = 2; n.strokeAlign = "OUTSIDE"; };
// PressScaleButtonStyle: scale 0.97 + opacity 0.92 on press (PillTabBar.swift:63-71)
const pressed = n => { n.opacity = 0.92; };

// -- focus ring and press style on their own
variants("Focus Ring", UI + "FocusChrome.swift:5", [
  [{ State: "Unfocused" }, c => { c.appendChild(F("Control", { dir: "H", pad: [0, "md"], h: 32, r: "navItem", fill: ["controlFill"], align: "CENTER" }, [T("Focusable control", "caption")])); }],
  [{ State: "Focused" }, c => { const f = F("Control", { dir: "H", pad: [0, "md"], h: 32, r: "navItem", fill: ["controlFill"], align: "CENTER" }, [T("Focusable control", "caption")]); focusRing(f); c.appendChild(f); }],
], { note: "livelyFocusRing(cornerRadius:) replaces the system focus rect on every custom control" });

// -- buttons
function primaryButton(c, s, kind) {
  const b = F("Button", { dir: "H", pad: [0, "lg"], gap: "xxs", h: 32, r: "sm", fill: ["primary"], align: "CENTER" });
  if (kind === "Plus") b.appendChild(I("plus", 14, "onPrimary"));
  if (kind === "Download") b.appendChild(I("arrow.down.to.line", 12, "onPrimary"));
  b.appendChild(T(kind === "Plus" ? "Add Wallpaper" : kind === "Download" ? "Download Logs" : "Choose a Video…", "caption", "onPrimary", { weight: "Semi Bold" }));
  if (s === "Pressed") pressed(b);
  if (s === "Focused") focusRing(b);
  if (s === "Disabled") b.opacity = 0.45;
  c.layoutMode = "HORIZONTAL"; c.primaryAxisSizingMode = "AUTO"; c.counterAxisSizingMode = "AUTO"; c.appendChild(b);
}
const asHug = c => { c.layoutMode = "HORIZONTAL"; c.primaryAxisSizingMode = "AUTO"; c.counterAxisSizingMode = "AUTO"; return c; };
variants("Button / Primary", `${UI}WelcomeSheet.swift:52, LibraryView.swift:99, LibraryView.swift:140, LoggerView.swift:104`,
  ["Text", "Plus", "Download"].flatMap(k => ["Default", "Pressed", "Focused", "Disabled"].map(s => [{ Content: k, State: s }, c => primaryButton(c, s, k)])),
  { note: "Disabled only on Download Logs when the log is empty (LoggerView.swift:123)" });
variants("Button / Primary Wide", `${UI}ScreenSetupPreviewView.swift:28`, states(["Default", "Pressed", "Focused"], (c, s) => {
  const b = F("Button", { dir: "H", pad: [12, "lg"], r: "md", fill: ["primary"], align: "CENTER", w: 404 },
    [T("Open Displays to assign wallpapers", "caption", "onPrimary", { weight: "Semi Bold" })]);
  asHug(c).appendChild(b); addSpacer(b); b.appendChild(I("chevron.right", 12, "onPrimary"));
  if (s === "Pressed") pressed(b); if (s === "Focused") focusRing(b);
}));
variants("Button / Tinted", `${UI}DisplaysView.swift:164`, states(["Default", "Pressed", "Focused"], (c, s) => {
  const b = F("Button", { dir: "H", pad: [0, "md"], h: 32, r: "sm", fill: ["primary", 0.12], stroke: ["primary", 0.28], align: "CENTER" },
    [T("Open Screen Recording Settings", "caption", "primary", { weight: "Semi Bold" })]);
  if (s === "Pressed") pressed(b); if (s === "Focused") focusRing(b); asHug(c).appendChild(b);
}));
variants("Button / Destructive Tinted", `${UI}PreferencesView.swift:269`, states(["Default", "Pressed", "Focused"], (c, s) => {
  const b = F("Button", { dir: "H", pad: [0, "md"], h: 32, r: "sm", fill: ["destructive", 0.1], stroke: ["destructive", 0.35], align: "CENTER" },
    [T("Reset…", "caption", "destructive", { weight: "Semi Bold" })]);
  if (s === "Pressed") pressed(b); if (s === "Focused") focusRing(b); asHug(c).appendChild(b);
}));
variants("Button / Outline", `${UI}LoggerView.swift:77`, states(["Default", "Pressed", "Copied", "Disabled"], (c, s) => {
  const b = F("Button", { dir: "H", pad: [7, 12], gap: 5, r: "sm", stroke: ["border", 0.55], align: "CENTER" });
  if (s === "Copied") b.appendChild(I("checkmark", 10, "foreground"));
  b.appendChild(T(s === "Copied" ? "Copied" : "Copy Logs", "caption", "foreground"));
  if (s === "Pressed") pressed(b); if (s === "Disabled") b.opacity = 0.45; asHug(c).appendChild(b);
}));
variants("Button / Capsule", `${UI}SettingsContainerView.swift:176`,
  ["Pause", "Resume", "Quit"].flatMap(a => ["Default", "Pressed", "Focused"].map(s => [{ Action: a, State: s }, c => {
    const tint = a === "Quit" ? "destructive" : "foreground";
    const b = F("Button", { dir: "H", pad: [0, "md"], gap: "xxs", h: 32, r: 16, fill: ["controlFill"], stroke: ["border", 0.45], align: "CENTER" });
    if (a !== "Quit") b.appendChild(I(a === "Pause" ? "pause.fill" : "play.fill", 12, tint));
    b.appendChild(T(a, "caption", tint, { weight: "Semi Bold" }));
    if (s === "Pressed") pressed(b); if (s === "Focused") focusRing(b); asHug(c).appendChild(b);
  }])), { note: "⌘P toggles Pause/Resume, ⌘Q quits" });
variants("Button / Text", `${UI}SettingsContainerView.swift:290, ScreenCardView.swift:257, 298, 337, LibraryView.swift:366-407, WelcomeSheet.swift:39`,
  ["Primary", "Muted", "Destructive"].flatMap(tone => ["Default", "Pressed", "Focused"].map(s => [{ Tone: tone, State: s }, c => {
    const color = tone === "Primary" ? "primary" : tone === "Muted" ? "mutedForeground" : "destructive";
    const b = F("Button", { dir: "H", pad: [4, 4], h: 24, r: "sm", align: "CENTER" },
      [T(tone === "Primary" ? "Apply" : tone === "Muted" ? "Not now" : "Remove", "caption", color, { weight: tone === "Primary" ? "Semi Bold" : "Medium" })]);
    if (s === "Pressed") pressed(b); if (s === "Focused") focusRing(b); asHug(c).appendChild(b);
  }])), { note: "labels in use: View, Reselect…, Got it, Apply to All, Apply, All displays, Remove, Not now" });
variants("Button / Dismiss", `${UI}DisplaysView.swift:55, ScreenCardView.swift:305, LibraryView.swift:265`, states(["Default", "Pressed", "Focused"], (c, s) => {
  const b = F("Button", { dir: "H", w: 28, h: 28, r: "sm", align: "CENTER", justify: "CENTER" }, [I("xmark", 10, "mutedForeground")]);
  if (s === "Pressed") pressed(b); if (s === "Focused") focusRing(b); asHug(c).appendChild(b);
}));
variants("Button / Remove Wallpaper", `${UI}ScreenCardView.swift:396`, states(["Default", "Pressed"], (c, s) => {
  const b = F("Button", { dir: "H", w: 32, h: 32, align: "CENTER", justify: "CENTER" }, [I("trash", 15, "destructive")]);
  if (s === "Pressed") pressed(b); asHug(c).appendChild(b);
}), { note: "opens the Remove wallpaper alert" });
variants("Button / Mute", `${UI}ScreenCardView.swift:454`, [["Muted", "speaker.slash.fill", null, "mutedForeground"], ["Unmuted", "speaker.wave.2.fill", ["primary", 0.15], "primary"]].map(([s, icon, fill, col]) =>
  [{ Audio: s }, c => { asHug(c).appendChild(F("Button", { dir: "H", w: 36, h: 36, r: 18, fill, align: "CENTER", justify: "CENTER" }, [I(icon, 15, col)])); }]),
  { note: "symbol swaps with .contentTransition(.symbolEffect(.replace)) unless Reduce Motion" });
variants("Button / Clear Video", `${UI}ScreenCardView.swift:794`, [[{ State: "Default" }, c => {
  asHug(c).appendChild(F("Button", { dir: "H", w: 20, h: 20, r: 10, fill: ["clearButtonBackground"], align: "CENTER", justify: "CENTER" }, [I("xmark", 10, "System/white")]));
}]]);
variants("Button / Library Overlay", `${UI}LibraryView.swift:324, 338`,
  [["Apply", "play.circle.fill", "System/white"], ["Remove", "trash.circle.fill", "destructive"]].flatMap(([a, icon, col]) => ["Default", "Hover"].map(s => [{ Action: a, State: s }, c => {
    const b = F("Button", { dir: "H", w: 40, h: 40, r: 20, fill: [col === "destructive" ? "destructive" : "System/black", col === "destructive" ? 0.18 : 0.25], align: "CENTER", justify: "CENTER" }, [I(icon, 26, col)]);
    if (s === "Default") b.opacity = 0.97; asHug(c).appendChild(b);
  }])), { note: "scale 0.97 until hover, 1.0 on hover; scrim 0.22 → 0.38" });

// -- navigation
variants("Tab / Primary", `${UI}SettingsContainerView.swift:143`,
  ["Displays", "Settings"].flatMap(tab => ["Selected", "Unselected", "Pressed", "Focused"].map(s => [{ Tab: tab, State: s }, c => {
    const sel = s !== "Unselected";
    const row = F("Content", { dir: "H", pad: ["sm", "md"], gap: "xxs", h: 32, align: "CENTER" },
      [I(tab === "Displays" ? "display" : "gearshape", 15, sel ? "foreground" : "mutedForeground"), T(tab, "nav", sel ? "foreground" : "mutedForeground")]);
    const col = F(`Tab / ${tab}`, { dir: "V", gap: "xxs", align: "CENTER" }, [row]);
    const line = R("Underline", 10, 2, sel ? ["primary"] : null); col.appendChild(line); line.layoutSizingHorizontal = "FILL";
    col.paddingLeft = 0; if (s === "Pressed") pressed(col); if (s === "Focused") focusRing(col);
    asHug(c).appendChild(col);
  }])));
function pillItem(c, s, label) {
  const sel = s === "Selected" || s === "Pressed";
  const b = F("Pill", { dir: "H", pad: ["sm", "md"], h: 32, r: "sm", fill: sel ? ["card"] : null, stroke: sel ? ["border", 0.45] : null, align: "CENTER",
    effects: sel ? [shadow("primary", 0.35, 8, 2)] : [] }, [T(label, "caption", sel ? "foreground" : "mutedForeground", { weight: sel ? "Semi Bold" : "Regular" })]);
  if (s === "Pressed") pressed(b);
  asHug(c).appendChild(b);
}
variants("Pill Tab Bar / Item", `${UI}PillTabBar.swift:23`, states(["Selected", "Unselected", "Pressed"], (c, s) => pillItem(c, s, "Wallpaper")),
  { note: "matchedGeometryEffect slides the selected pill (Motion.normal); the teal glow is removed under Reduce Motion" });
variants("Pill Tab Bar", `${UI}PillTabBar.swift:4, ScreenCardView.swift:69`, ["Wallpaper", "Light & Dark"].map(sel => [{ Selection: sel }, c => {
  const bar = F("Pill Tab Bar", { dir: "H", pad: "tiny", gap: 2, r: "md", fill: ["foreground", 0.05], align: "CENTER" }, [
    inst("Pill Tab Bar / Item", { State: sel === "Wallpaper" ? "Selected" : "Unselected" }, { name: "Tab / Wallpaper", text: { Label: "Wallpaper" } }),
    inst("Pill Tab Bar / Item", { State: sel === "Wallpaper" ? "Unselected" : "Selected" }, { name: "Tab / Light & Dark", text: { Label: "Light & Dark" } }),
  ]);
  asHug(c).appendChild(bar);
}]));
const SECTIONS = [["General", "gearshape"], ["Playback", "play.circle"], ["Screen Setup", "rectangle.3.group"], ["Logs", "doc.text"], ["About", "info.circle"]];
variants("Sidebar Row", `${UI}PreferencesView.swift:113`, states(["Selected", "Unselected", "Pressed"], (c, s) => {
  const sel = s !== "Unselected";
  const r = F("Row", { dir: "H", pad: ["sm", "md"], gap: "sm", h: 32, w: 136, r: "navItem", fill: sel ? ["selectionFill"] : null, align: "CENTER" },
    [I("gearshape", 14, sel ? "primary" : "mutedForeground"), T("General", "caption", sel ? "primary" : "mutedForeground", { weight: sel ? "Semi Bold" : "Regular" })]);
  if (s === "Pressed") pressed(r); asHug(c).appendChild(r);
}), { note: "five sections: General, Playback, Screen Setup, Logs, About (SettingsSection, PreferencesView.swift:7)" });
// The sidebar icon differs per section; a set per section keeps the right Lucide drawing in each row.
variants("Sidebar Row / Section", `${UI}PreferencesView.swift:7`, SECTIONS.flatMap(([title, icon]) => ["Selected", "Unselected"].map(s => [{ Section: title, State: s }, c => {
  const sel = s === "Selected";
  asHug(c).appendChild(F("Row", { dir: "H", pad: ["sm", "md"], gap: "sm", h: 32, w: 136, r: "navItem", fill: sel ? ["selectionFill"] : null, align: "CENTER" },
    [I(icon, 14, sel ? "primary" : "mutedForeground"), T(title, "caption", sel ? "primary" : "mutedForeground", { weight: sel ? "Semi Bold" : "Regular" })]));
}])));

// -- native controls (AppKit-backed SwiftUI controls, drawn to match macOS)
variants("Control / Switch", `${UI}PreferencesView.swift:470 (Toggle .switch, tint primary)`, ["On", "Off", "Disabled"].map(s => [{ Value: s }, c => {
  const on = s === "On";
  const track = F("Track", { w: 38, h: 22, r: 11, fill: on ? ["primary"] : ["foreground", 0.1] });
  const knob = E("Knob", 18, ["System/white"]); knob.effects = [shadow("System/black", 0.25, 2, 1)];
  track.appendChild(knob); knob.x = on ? 18 : 2; knob.y = 2; if (s === "Disabled") track.opacity = 0.45;
  asHug(c).appendChild(track);
}]));
variants("Control / Popup", `${UI}PreferencesView.swift:500, ScreenCardView.swift:431, LibraryView.swift:75 (Picker .menu)`, states(["Default", "Pressed"], (c, s) => {
  const b = F("Popup", { dir: "H", pad: [3, 6, 3, 9], gap: 6, h: 22, r: 5, fill: ["card"], stroke: ["border", 1], align: "CENTER", effects: [shadow("System/black", 0.08, 1, 0.5)] },
    [T("System", "body"), I("chevron.up.chevron.down", 12, "mutedForeground")]);
  if (s === "Pressed") setP(b, "fills", [paint("foreground", 0.1)]); asHug(c).appendChild(b);
}));
variants("Control / Slider", `${UI}PreferencesView.swift:323, ScreenCardView.swift:484 (Slider, tint primary)`, [["Wide", 404, 0.3], ["Compact", 100, 0.6]].map(([k, w, v]) => [{ Size: k }, c => {
  const s = F("Slider", { w, h: 20 });
  const track = R("Track", w, 4, ["foreground", 0.12], 2); s.appendChild(track); track.y = 8;
  const fill = R("Fill", w * v, 4, ["primary"], 2); s.appendChild(fill); fill.y = 8;
  const knob = E("Knob", 18, ["System/white"]); knob.effects = [shadow("System/black", 0.3, 2, 1)]; s.appendChild(knob); knob.x = w * v - 9; knob.y = 1;
  c.appendChild(s); c.resize(w, 20);
}]));
variants("Control / Spinner", `${UI}ScreenCardView.swift:764, VideoThumbnailView.swift:81 (ProgressView)`, [[{ Size: "Small" }, c => {
  const s = F("Spinner", { w: 16, h: 16 });
  for (let i = 0; i < 8; i++) { const r = R(`Spoke ${i}`, 2, 5, ["mutedForeground", 0.2 + i * 0.1], 1); s.appendChild(r); const a = i * Math.PI / 4;
    r.x = 7 + Math.sin(a) * 5; r.y = 5.5 - Math.cos(a) * 5; r.rotation = -i * 45; }
  c.appendChild(s); c.resize(16, 16);
}]]);

// -- settings building blocks
variants("Pane Header", `${UI}PreferencesView.swift:184`, [[{ State: "Default" }, c => {
  asHug(c).appendChild(F("Pane Header", { dir: "V", gap: "xs", pad: ["lg", "lg", "md", "lg"], w: 452 }, [T("General", "title", "foreground", { name: "Title" }),
    T("Configure how Lively behaves on your Mac.", "caption", "mutedForeground", { name: "Subtitle" })]));
}]]);
function settingsRow(c, title, subtitle, trailing) {
  const row = F("Row", { dir: "H", pad: [10, 0], gap: "md", w: 404, align: "CENTER" });
  const txt = F("Text", { dir: "V", gap: 3 }, [T(title, "body", "foreground", { weight: "Semi Bold", name: "Title" })]);
  row.appendChild(txt); txt.layoutGrow = 1;
  txt.appendChild(wrapFill(T(subtitle, "caption", "mutedForeground", { name: "Subtitle" })));
  row.appendChild(trailing);
  asHug(c).appendChild(row);
}
variants("Settings Row / Toggle", `${UI}PreferencesView.swift:456`, ["On", "Off"].map(v => [{ Value: v }, c =>
  settingsRow(c, "Launch at Login", "Start Lively automatically when you log in.", inst("Control / Switch", { Value: v }, { name: "Switch" }))]));
variants("Settings Row / Picker", `${UI}PreferencesView.swift:481`, [[{ State: "Default" }, c => {
  const p = inst("Control / Popup", {}, { name: "Popup", text: { Label: "System" } });
  settingsRow(c, "Appearance", "Light, Dark, or match your Mac’s system setting.", p);
}]]);
variants("Settings Row / Slider", `${UI}PreferencesView.swift:311`, [[{ State: "Default" }, c => {
  const col = F("Row", { dir: "V", gap: "sm", pad: [8, 0], w: 404 });
  const top = F("Header", { dir: "H", align: "CENTER" }, [T("Pause below", "body", "foreground", { weight: "Semi Bold", name: "Title" })]);
  col.appendChild(top); grow(top); addSpacer(top); top.appendChild(T("35%", "body", "primary", { weight: "Semi Bold", name: "Value" }));
  const sl = inst("Control / Slider", { Size: "Wide" }, { name: "Slider" }); col.appendChild(sl);
  col.appendChild(wrapFill(T("Wallpapers pause on battery when charge is at or below this level. Minimum is 25%.", "footnote", "mutedForeground", { name: "Footnote" })));
  asHug(c).appendChild(col);
}]], { note: "shown only while Pause on Battery is on; step 5, range from AppPreferences.batteryThresholdRange" });
variants("Settings Row / Note", `${UI}PreferencesView.swift:229`, [[{ State: "Default" }, c => {
  const r = F("Row", { dir: "H", pad: [6, 0], w: 404 }); r.appendChild(wrapFill(T("Always pauses at 25% or below on battery, even if Pause on Battery is off.", "footnote", "mutedForeground")));
  asHug(c).appendChild(r);
}]]);
variants("Settings Row / Reset Data", `${UI}PreferencesView.swift:257`, [[{ State: "Default" }, c => {
  const row = F("Row", { dir: "H", gap: "md", pad: ["xs", 0], w: 404, align: "CENTER" });
  const txt = F("Text", { dir: "V", gap: "tiny" }, [T("Reset Data", "body", "foreground", { weight: "Semi Bold", name: "Title" })]);
  row.appendChild(txt); txt.layoutGrow = 1;
  txt.appendChild(wrapFill(T("Remove all wallpapers and preferences. This cannot be undone.", "footnote", "mutedForeground", { name: "Subtitle" })));
  row.appendChild(inst("Button / Destructive Tinted", {}, { name: "Button / Reset…" }));
  asHug(c).appendChild(row);
}]]);
variants("Divider", `${UI}PreferencesView.swift:450 (cardDivider), ScreenCardView.swift:65`, [["Card", 404], ["Full", 572]].map(([k, w]) => [{ Width: k }, c => {
  c.appendChild(R("Line", w, 1, ["border"])); c.resize(w, 1);
}]));

// -- banners, tips, toasts
function bannerRow(icon, iconColor, text, bg, o = {}) {
  const b = F("Banner", { dir: "H", pad: ["sm", "lg"], gap: "sm", w: 620, h: 36, fill: [bg[0], bg[1]], align: "CENTER" },
    [I(icon, 14, iconColor), T(text, "caption", "foreground", { weight: o.weight || "Medium", name: "Message" })]);
  return b;
}
variants("Banner / Status", `${UI}SettingsContainerView.swift:244`, [
  ["Update", c => { const b = bannerRow("arrow.down.circle.fill", "primary", "Update available: v1.3.0", ["primary", 0.12], { weight: "Semi Bold" });
    addSpacer(b); b.appendChild(inst("Button / Text", { Tone: "Primary" }, { name: "Button / View", text: { Label: "View" } })); c.appendChild(b); }],
  ["Thermal", c => c.appendChild(bannerRow("thermometer.medium", "System/systemOrange", "Mac running hot. Lively paused until it cools down.", ["System/systemOrange", 0.1]))],
  ["Battery", c => c.appendChild(bannerRow("battery.25", "mutedForeground", "Battery 31%. Wallpapers paused (threshold 35%). Plug in to resume.", ["mutedForeground", 0.1]))],
  ["Battery forced", c => c.appendChild(bannerRow("battery.0percent", "System/systemOrange", "Battery 22%. Wallpapers paused (required at 25% or below).", ["System/systemOrange", 0.1]))],
  ["Paused", c => c.appendChild(bannerRow("pause.circle.fill", "mutedForeground", "Wallpapers paused. Press Resume to play again.", ["mutedForeground", 0.1]))],
].map(([k, b]) => [{ Kind: k }, c => { c.resize(620, 36); b(c); }]), { note: "update first, then one of thermal / battery / paused (activeBannerKinds, :218)" });
variants("Banner / Error", `${UI}PreferencesView.swift:515, LibraryView.swift:257`, ["No", "Yes"].map(d => [{ Dismissible: d }, c => {
  const b = F("Banner", { dir: "H", pad: "md", gap: "sm", w: 404, r: "md", fill: ["destructive", 0.1], stroke: ["destructive", 0.3], align: "CENTER" },
    [I("exclamationmark.triangle.fill", 14, "destructive")]);
  const t = T(d === "Yes" ? "Dune Sunset.mp4: The file isn’t H.264 or HEVC." : "Could not save settings. Check disk space and try again.", "caption", "foreground", { name: "Message" });
  b.appendChild(t); if (d === "Yes") { addSpacer(b); b.appendChild(inst("Button / Dismiss", {}, { name: "Button / Dismiss error" })); }
  asHug(c).appendChild(b);
}]), { note: "Settings: ConfigStore errors (message(for:), :554); Library: add/apply errors with a dismiss button" });
variants("Banner / Tip", `${UI}DisplaysView.swift:41`, [[{ State: "Default" }, c => {
  const b = F("Tip", { dir: "H", pad: "md", gap: "sm", w: 572, r: "md", fill: ["primary", 0.1], stroke: ["primary", 0.22], align: "MIN" }, [I("lightbulb.fill", 14, "primary")]);
  const t = T("Drop a video on a display card, or click the zone to browse. H.264 / HEVC only.", "caption", "foreground", { name: "Message" });
  b.appendChild(t); t.layoutGrow = 1; t.textAutoResize = "HEIGHT";
  b.appendChild(inst("Button / Dismiss", {}, { name: "Button / Dismiss tip" }));
  asHug(c).appendChild(b);
}]], { note: "first run only, until dismissed (AppPreferences.hasDismissedDisplaysTip)" });
variants("Banner / File Missing", `${UI}ScreenCardView.swift:244`, [[{ State: "Default" }, c => {
  const b = F("Banner", { dir: "H", pad: "md", gap: "sm", w: 548, r: "sm", fill: ["System/systemOrange", 0.12], align: "CENTER" }, [I("exclamationmark.triangle.fill", 14, "System/systemOrange")]);
  const txt = F("Text", { dir: "V", gap: 2 }, [T("File missing", "caption", "foreground", { weight: "Semi Bold", name: "Title" })]);
  b.appendChild(txt); txt.layoutGrow = 1;
  txt.appendChild(wrapFill(T("The video was moved or deleted. Reselect it to restore this wallpaper.", "footnote", "mutedForeground", { name: "Body" })));
  b.appendChild(inst("Button / Text", { Tone: "Primary" }, { name: "Button / Reselect…", text: { Label: "Reselect…" } }));
  asHug(c).appendChild(b);
}]]);
variants("Banner / Playing", `${UI}ScreenCardView.swift:282`, ["Basic", "Apply to All", "Quality hint"].map(k => [{ Variant: k }, c => {
  const b = F("Banner", { dir: "H", pad: "md", gap: "sm", w: 548, r: "sm", fill: ["primary", 0.1], stroke: ["primary", 0.22], align: "CENTER" }, [I("checkmark.circle.fill", 14, "primary")]);
  const txt = F("Text", { dir: "V", gap: 2 }, [T("Playing on this display", "caption", "foreground", { weight: "Semi Bold", name: "Title" })]);
  b.appendChild(txt); txt.layoutGrow = 1;
  if (k === "Quality hint") txt.appendChild(wrapFill(T("If your Mac gets warm, try Power Saver under Settings → Playback.", "footnote", "mutedForeground", { name: "Hint" })));
  if (k === "Apply to All") b.appendChild(inst("Button / Text", { Tone: "Primary" }, { name: "Button / Apply to All", text: { Label: "Apply to All" } }));
  b.appendChild(inst("Button / Dismiss", {}, { name: "Button / Dismiss playing status" }));
  asHug(c).appendChild(b);
}]), { note: "sticky after an assignment; hint only with High Quality playback; Apply to All only with 2+ displays" });
variants("Banner / Spaces Coach", `${UI}ScreenCardView.swift:328`, [[{ State: "Default" }, c => {
  const b = F("Banner", { dir: "H", pad: "md", gap: "sm", w: 548, r: "sm", fill: ["controlFill", 0.95], stroke: ["border", 0.4], align: "CENTER" }, [I("rectangle.on.rectangle", 14, "primary")]);
  const t = T("Tip: switch Spaces (Control + ←/→) to set a different wallpaper on another desktop.", "footnote", "foreground", { name: "Message" });
  b.appendChild(t); t.layoutGrow = 1; t.textAutoResize = "HEIGHT";
  b.appendChild(inst("Button / Text", { Tone: "Primary" }, { name: "Button / Got it", text: { Label: "Got it" } }));
  asHug(c).appendChild(b);
}]], { note: "after the first assignment until Got it (AppPreferences.hasSeenSpacesCoach)" });
variants("Toast / Error", `${UI}ScreenCardView.swift:165`, [[{ State: "Default" }, c => {
  asHug(c).appendChild(F("Toast", { dir: "H", pad: ["xxs", "md"], r: "sm", fill: ["destructive", 0.92] },
    [T("Playback failed: The file couldn’t be opened.", "footnote", "onDestructive", { weight: "Medium", name: "Message" })]));
}]], { note: "slides in from the top edge, auto-hides after 5 s (showError, :614); validation errors use the same toast" });

// -- video, drop zone, card parts
variants("Video Thumbnail", `${UI}VideoThumbnailView.swift:55`, ["Loaded", "Loading", "No preview", "No preview (compact)"].map(s => [{ State: s }, c => {
  const w = 240, h = 90;
  const f = F("Thumbnail", { w, h, r: "sm", fill: ["controlFill"], clip: true });
  if (s === "Loaded") { const im = imageRect("Frame", "clip:Ocean Drift", w, h); f.appendChild(im); }
  else if (s === "Loading") { const sp = inst("Control / Spinner"); f.appendChild(sp); sp.x = w / 2 - 8; sp.y = h / 2 - 8; }
  else { const col = F("Placeholder", { dir: "V", gap: 4, align: "CENTER" }, [I("film", s === "No preview" ? 15 : 10, "mutedForeground")]);
    if (s === "No preview") col.appendChild(T("No preview", "footnote", "mutedForeground"));
    f.appendChild(col); col.x = (w - col.width) / 2; col.y = (h - col.height) / 2; }
  c.appendChild(f); c.resize(w, h);
}]), { note: "first frame at 1 s via AVAssetImageGenerator; fades in (Motion.normal)" });
function dropZone(c, state, role) {
  const titled = role !== "Wallpaper";
  const targeted = state.startsWith("Targeted");
  const z = F("Drop Zone", { dir: "V", pad: "md", w: titled ? 268 : 548, r: "md", fill: targeted ? ["primary", 0.12] : ["controlFill", 0.55], align: "CENTER" });
  const iw = (titled ? 268 : 548) - 24;
  if (state === "Validating") {
    const box = F("Progress", { dir: "H", w: iw, h: 80, align: "CENTER", justify: "CENTER" }, [inst("Control / Spinner")]); z.appendChild(box);
  } else if (state === "Assigned") {
    const name = role === "Dark mode" ? "City Rain.mp4" : role === "Light mode" ? "Aurora Loop.mov" : "Ocean Drift.mp4";
    const th = F("Thumbnail", { w: iw, h: 90, r: "sm", clip: true });
    th.appendChild(imageRect("Frame", role === "Dark mode" ? "clip:City Rain" : role === "Light mode" ? "clip:Aurora Loop" : "clip:Ocean Drift", iw, 90));
    const badge = F("Badge / Click to change", { dir: "H", pad: ["tiny", "xxs"], r: "sm", fill: ["overlayBackground"] }, [T("Click to change", "badge", "System/white")]);
    th.appendChild(badge); badge.x = 6; badge.y = 90 - 6 - 16;
    const clr = inst("Button / Clear Video", {}, { name: "Button / Remove video" }); th.appendChild(clr); clr.x = iw - 26; clr.y = 6;
    z.appendChild(th);
    z.appendChild(F("File", { dir: "H", gap: "xxs", pad: ["xs", "sm"], align: "CENTER" }, [I("checkmark.circle.fill", 12, "primary"), T(name, "body", "foreground", { weight: "Medium", name: "File name" })]));
    if (titled) z.appendChild(T(role, "caption", "mutedForeground", { name: "Role" }));
    z.itemSpacing = SP.sm;
  } else if (state === "File missing") {
    z.appendChild(F("Missing", { dir: "V", gap: "xxs", w: iw, h: 80, align: "CENTER", justify: "CENTER" },
      [I("exclamationmark.triangle", 26, "System/systemOrange"), T(titled ? `${role}: file missing — reselect` : "File missing — click to reselect", "caption", "mutedForeground", { name: "Message" })]));
  } else {
    const inner = F("Target", { dir: "V", gap: "xxs", w: iw, h: 80, r: "sm", align: "CENTER", justify: "CENTER",
      stroke: state === "Targeted" ? ["primary", 1, 2] : state === "Targeted (Reduce Motion)" ? ["primary", 0.68, 1.5] : ["border", 0.52, 1.5],
      dash: state === "Targeted" ? undefined : [6, 4] });
    inner.appendChild(I(targeted ? "arrow.down.circle.fill" : (role === "Light mode" ? "sun.max.fill" : role === "Dark mode" ? "moon.stars.fill" : "film"), 26, targeted ? "primary" : "mutedForeground"));
    if (targeted) inner.appendChild(T("Drop here", "caption", "foreground"));
    else if (!titled) inner.appendChild(T("Drop a video, or click to browse", "caption", "mutedForeground", { name: "Hint" }));
    else { inner.appendChild(T(role, "caption", "foreground", { weight: "Semi Bold", name: "Role" })); inner.appendChild(T("Drop a video, or click to browse", "footnote", "mutedForeground", { name: "Hint" })); }
    z.appendChild(inner);
  }
  asHug(c).appendChild(z);
}
variants("Drop Zone", `${UI}ScreenCardView.swift:691 (DropZoneView)`, [
  ...["Empty", "Targeted", "Targeted (Reduce Motion)", "Validating", "Assigned", "File missing"].map(s => ["Wallpaper", s]),
  ...["Empty", "Targeted", "Assigned", "File missing"].map(s => ["Light mode", s]),
  ...["Empty", "Targeted", "Assigned", "File missing"].map(s => ["Dark mode", s]),
].map(([role, s]) => [{ Role: role, State: s }, c => dropZone(c, s, role)]),
  { note: "Targeted: fill primary 12 %, scale 1.03 (Motion.dropTarget), rotating teal aurora stroke (linear 1.8 s); Reduce Motion: dashed primary stroke instead" });
variants("Display Header", `${UI}ScreenCardView.swift:363`, ["Empty", "Assigned", "Light & Dark"].map(s => [{ State: s }, c => {
  const h = F("Display Header", { dir: "H", pad: "lg", gap: "md", w: 572, align: "CENTER" }, [I("display", 18, "mutedForeground")]);
  const txt = F("Text", { dir: "V", gap: 2 }, [F("Name", { dir: "H", gap: "sm", align: "MAX" },
    [T("Display 1", "section", "mutedForeground", { name: "Index" }), T("Built-in Display", "title", "foreground", { name: "Display name" })])]);
  if (s !== "Empty") txt.appendChild(T(s === "Assigned" ? "Ocean Drift.mp4" : "Aurora Loop.mov · City Rain.mp4", "mono", "mutedForeground", { name: "File label" }));
  h.appendChild(txt); addSpacer(h);
  if (s !== "Empty") h.appendChild(inst("Button / Remove Wallpaper", {}, { name: "Button / Remove wallpaper" }));
  asHug(c).appendChild(h);
}]));
variants("Display Settings Row", `${UI}ScreenCardView.swift:419`, ["Muted", "Unmuted"].map(a => [{ Audio: a }, c => {
  const col = F("Display Settings", { dir: "V", w: 572 });
  const div = inst("Divider", { Width: "Full" }); col.appendChild(div);
  const r = F("Row", { dir: "H", pad: ["md", "lg"], gap: "md", align: "CENTER" },
    [F("Scale", { dir: "H", gap: "sm", align: "CENTER" }, [T("Scale", "caption", "mutedForeground", { weight: "Semi Bold" }), inst("Control / Popup", {}, { name: "Popup / Scale", text: { Label: "Fill" } })])]);
  col.appendChild(r); grow(r); addSpacer(r);
  r.appendChild(inst("Button / Mute", { Audio: a }, { name: a === "Muted" ? "Button / Unmute" : "Button / Mute" }));
  if (a === "Unmuted") r.appendChild(inst("Control / Slider", { Size: "Compact" }, { name: "Slider / Volume" }));
  asHug(c).appendChild(col);
}]), { note: "Scale: Fill / Fit; volume slider only while unmuted" });

// -- screen card (composite)
const CARD_STATES = ["Empty", "Targeted", "Validating", "Invalid video", "Playing", "Playing (2+ displays)", "Assigned", "Assigned (sound on)",
  "Light & Dark", "Light & Dark (one video)", "File missing"];
variants("Screen Card", `${UI}ScreenCardView.swift:10`, CARD_STATES.map(s => [{ State: s }, c => {
  const card = F("Screen Card", { dir: "V", w: 572, r: "lg", fill: ["card", 0.88], stroke: ["border", 0.45] });
  const assigned = !["Empty", "Targeted", "Validating", "Invalid video"].includes(s);
  const ld = s.startsWith("Light & Dark");
  card.appendChild(inst("Display Header", { State: !assigned ? "Empty" : ld ? "Light & Dark" : "Assigned" }, { name: "Display Header",
    text: s === "Light & Dark (one video)" ? { "File label": "Aurora Loop.mov" } : {} }));
  card.appendChild(inst("Divider", { Width: "Full" }, { name: "Divider" }));
  const tabs = F("Mode", { dir: "V", gap: "sm", pad: "md", w: 572, align: "CENTER" }, [inst("Pill Tab Bar", { Selection: ld ? "Light & Dark" : "Wallpaper" })]);
  if (ld) tabs.appendChild(T("Different videos for light and dark mode", "footnote", "mutedForeground", { name: "Hint", w: 548 }));
  card.appendChild(tabs);
  if (s === "File missing") card.appendChild(F("Missing", { dir: "H", pad: [0, "md", "sm", "md"] }, [inst("Banner / File Missing")]));
  const zones = F("Drop Zones", { dir: "H", gap: "md", pad: [0, "md", "md", "md"] });
  if (ld) {
    zones.appendChild(inst("Drop Zone", { Role: "Light mode", State: "Assigned" }, { name: "Drop Zone / Light mode" }));
    zones.appendChild(inst("Drop Zone", { Role: "Dark mode", State: s === "Light & Dark" ? "Assigned" : "Empty" }, { name: "Drop Zone / Dark mode" }));
  } else {
    const st = s === "Targeted" ? "Targeted" : s === "Validating" ? "Validating" : s === "File missing" ? "File missing" : assigned ? "Assigned" : "Empty";
    zones.appendChild(inst("Drop Zone", { Role: "Wallpaper", State: st }, { name: "Drop Zone / Wallpaper" }));
  }
  card.appendChild(zones);
  if (s.startsWith("Playing")) {
    card.appendChild(F("Playing", { dir: "H", pad: [0, "md", "sm", "md"] }, [inst("Banner / Playing", { Variant: s === "Playing" ? "Quality hint" : "Apply to All" })]));
    card.appendChild(F("Coach", { dir: "H", pad: [0, "md", "sm", "md"] }, [inst("Banner / Spaces Coach")]));
  }
  if (assigned) card.appendChild(inst("Display Settings Row", { Audio: s === "Assigned (sound on)" ? "Unmuted" : "Muted" }, { name: "Display Settings" }));
  if (s === "Invalid video") { const t = inst("Toast / Error", {}, { name: "Toast / Error", text: { Message: "This file isn’t H.264 or HEVC. Convert it and try again." } }); card.appendChild(t); abs(t, (572 - t.width) / 2, 8); }
  asHug(c).appendChild(card);
}]), { note: "composed from instances; Invalid video shows the VideoValidator message toast" });

// -- displays tab parts
variants("Library Entry", `${UI}DisplaysView.swift:197`, states(["Default", "Pressed", "Focused"], (c, s) => {
  const b = F("Library Entry", { dir: "H", pad: "md", gap: "md", w: 572, h: 48 + 12, r: "md", fill: ["card", 0.88], stroke: ["border", 0.35], align: "CENTER" },
    [I("sparkles.rectangle.stack", 18, "mutedForeground"), F("Text", { dir: "V", gap: "tiny" }, [T("Wallpaper Library", "section", "foreground", { name: "Title" }),
      T("Save videos once and reuse them on any display.", "footnote", "mutedForeground", { name: "Subtitle" })])]);
  addSpacer(b); b.appendChild(I("chevron.right", 12, "mutedForeground"));
  if (s === "Pressed") pressed(b); if (s === "Focused") focusRing(b); asHug(c).appendChild(b);
}), { note: "opens the Wallpaper Library window" });
variants("Metrics Footer", `${UI}DisplaysView.swift:243`, [[{ State: "Default" }, c => {
  const f = F("Metrics", { dir: "V", gap: "tiny", w: 572, align: "CENTER" }, [F("Count", { dir: "H", gap: "xs", align: "CENTER" },
    [T("Active", "caption", "mutedForeground"), T("12", "caption", "primary", { weight: "Semi Bold", name: "Days" }), T("days.", "caption", "mutedForeground")]),
    T("Counts days Lively was actively rendering.", "footnote", "mutedForeground", { opacity: 0.7 }), T("Stored only on this device. Never uploaded.", "footnote", "mutedForeground", { opacity: 0.7 })]);
  asHug(c).appendChild(f);
}]], { note: "hidden until a wallpaper has played; counts up 40 ms per step unless Reduce Motion" });
variants("Breathing Dots", `${UI}BreathingDotsView.swift:4`, [["Rest", 0.35, 0.92], ["Peak", 0.9, 1], ["Reduce Motion", 0.55, 1]].map(([k, o, s]) => [{ Phase: k }, c => {
  const r = F("Dots", { dir: "H", gap: "xs", align: "CENTER" }); for (let i = 0; i < 3; i++) r.appendChild(E(`Dot ${i + 1}`, 5 * s, ["primary", o]));
  asHug(c).appendChild(r);
}]), { note: "easeInOut 0.45 s, autoreverse, 0 / 40 / 80 ms stagger; static at 55 % under Reduce Motion" });
function stateCard(title, body, withDots) {
  const f = F("Card", { dir: "V", gap: "md", pad: "lg", w: 572, r: "lg", fill: ["card", 0.88], stroke: ["border", 0.42] });
  if (withDots) f.appendChild(F("Status", { dir: "H", gap: "md", align: "CENTER" }, [inst("Breathing Dots", { Phase: "Peak" }), T(title, "body", "mutedForeground", { name: "Title" })]));
  else f.appendChild(T(title, "body", "foreground", { weight: "Semi Bold", name: "Title" }));
  f.appendChild(wrapFill(T(body, withDots ? "footnote" : "caption", "mutedForeground", { name: "Body" })));
  f.appendChild(inst("Button / Tinted", {}, { name: "Button / Open Screen Recording Settings" }));
  return f;
}
variants("Empty State / Displays", `${UI}DisplaysView.swift:114, 139`, [
  [{ State: "No displays" }, c => asHug(c).appendChild(stateCard("No displays detected", "Connect a monitor or enable Screen Recording for Lively so Spaces and displays can be detected.", false))],
  [{ State: "Detecting" }, c => asHug(c).appendChild(stateCard("Detecting displays...", "If this takes more than a few seconds, grant Screen Recording to Lively in System Settings.", true))],
]);

// -- settings: screen setup map, logs, about
variants("Display Preview Card", `${UI}ScreenSetupPreviewView.swift:140`, [["Wallpaper", 150, 88], ["No wallpaper", 150, 88], ["Small", 56, 40]].map(([k, w, h]) => [{ State: k }, c => {
  const f = F("Display", { w, h, r: "sm", fill: ["controlFill"], stroke: ["border", 0.6], clip: true, effects: [shadow("Shadow/color", 1, 3, 1)] });
  if (k === "Wallpaper") f.appendChild(imageRect("Frame", "clip:Aurora Loop", w, h));
  else { const col = F("Placeholder", { dir: "V", gap: 4, align: "CENTER" }, [I("photo", 13, "mutedForeground")]);
    if (k === "No wallpaper") col.appendChild(T("No wallpaper", "badge", "mutedForeground", { weight: "Medium" }));
    f.appendChild(col); col.x = (w - col.width) / 2; col.y = (h - col.height) / 2 - 6; }
  const b = F("Badge", { dir: "H", pad: [2, "xs"], r: 3, fill: ["overlayBackground"] }, [T(k === "Small" ? "Side" : "Studio Display", "badge", "System/white", { name: "Display name" })]);
  f.appendChild(b); b.x = 4; b.y = h - 4 - b.height;
  c.appendChild(f); c.resize(w, h);
}]), { note: "labels hidden below 64 pt height; 'No wallpaper' hidden below 56 pt" });
variants("Screen Setup Map", `${UI}ScreenSetupPreviewView.swift:11`, [["Displays", true], ["No displays", false]].map(([k, has]) => [{ State: k }, c => {
  if (!has) {
    asHug(c).appendChild(F("Empty", { dir: "V", gap: "sm", pad: "xl", w: 404, r: "lg", fill: ["controlFill"], align: "CENTER" },
      [I("display.2", 26, "mutedForeground"), T("No displays detected", "body", "foreground", { weight: "Semi Bold" }),
       T("Connect a monitor or enable Screen Recording for Lively.", "caption", "mutedForeground", { align: "CENTER" })]));
    return;
  }
  const col = F("Screen Setup", { dir: "V", gap: "md", w: 404 });
  const map = F("Map", { w: 404, h: 224, r: "lg", fill: ["System/textBackgroundColor"], stroke: ["border", 0.5] });
  const a = inst("Display Preview Card", { State: "Wallpaper" }, { name: "Display / Built-in Display", text: { "Display name": "Built-in Display" } });
  const b = inst("Display Preview Card", { State: "No wallpaper" }, { name: "Display / Studio Display" });
  map.appendChild(a); map.appendChild(b); a.x = 40; a.y = 80; a.resize(118, 77); b.x = 166; b.y = 52; b.resize(196, 110);
  col.appendChild(map); col.appendChild(inst("Button / Primary Wide", {}, { name: "Button / Open Displays to assign wallpapers" }));
  asHug(c).appendChild(col);
}]), { note: "live, scaled map of NSScreen frames (DisplayLayoutCalculator, :108)" });
variants("Log Row", `${UI}LoggerView.swift:159`, [["Info", "foreground", "Lively started (fixture session)"], ["Warning", "System/systemOrange", "Thumbnail generation failed: fixture clip has no frame at 1 s"],
  ["Error", "destructive", "Playback failed: The file “City Rain.mp4” couldn’t be opened."], ["Debug", "mutedForeground", "Resolved static via security-scoped bookmark"]].map(([lvl, col, msg]) => [{ Level: lvl }, c => {
  const r = F("Log Row", { dir: "H", pad: [8, 12], w: 404, align: "MIN" }, [T(lvl, "footnote", col, { weight: "Semi Bold", name: "Level", w: 72 })]);
  const m = T(msg, "footnote", "foreground", { name: "Message", lines: 3 }); r.appendChild(m); m.layoutGrow = 1; m.textAutoResize = "HEIGHT";
  r.appendChild(T("Nov 30, 2026 9:50:55 PM", "footnote", "mutedForeground", { name: "Time", w: 104, align: "RIGHT" }));
  asHug(c).appendChild(r);
}]), { note: "time column is 148 pt in code; narrowed here to fit the 404 pt pane at this type size" });
variants("Log Table", `${UI}LoggerView.swift:28`, ["Entries", "Empty", "Copied"].map(s => [{ State: s }, c => {
  const t = F("Log Table", { dir: "V", w: 404, h: 336, r: "lg", fill: ["controlFill"], stroke: ["border", 0.55], clip: true });
  const head = F("Header", { dir: "H", pad: [8, 12], fill: ["controlFill", 0.6] }, [T("Level", "footnote", "mutedForeground", { weight: "Semi Bold", w: 72 })]);
  t.appendChild(head); grow(head); const mh = T("Message", "footnote", "mutedForeground", { weight: "Semi Bold" }); head.appendChild(mh); mh.layoutGrow = 1;
  head.appendChild(T("Time", "footnote", "mutedForeground", { weight: "Semi Bold", w: 104, align: "RIGHT" }));
  t.appendChild(grow(R("Divider", 404, 1, ["border"])));
  const body = F("Rows", { dir: "V" }); t.appendChild(body); grow(body, true, true);
  if (s === "Empty") {
    const e = F("Empty", { dir: "V", gap: "sm", pad: [36, 16], align: "CENTER" }, [I("text.alignleft", 26, "mutedForeground"), T("No activity yet", "body", "foreground", { weight: "Semi Bold" }),
      T("Logs will appear here as Lively runs.", "caption", "mutedForeground")]);
    body.appendChild(e); grow(e);
  } else for (const lvl of ["Info", "Info", "Debug", "Warning", "Error"]) { const r = inst("Log Row", { Level: lvl }); body.appendChild(r); grow(r); body.appendChild(grow(R("Divider", 404, 1, ["border", 0.5]))); }
  t.appendChild(grow(R("Divider", 404, 1, ["border"])));
  const foot = F("Footer", { dir: "H", pad: 12, gap: "sm", align: "CENTER" }, [inst("Button / Outline", { State: s === "Empty" ? "Disabled" : s === "Copied" ? "Copied" : "Default" }, { name: "Button / Copy Logs" })]);
  t.appendChild(foot); grow(foot); addSpacer(foot);
  foot.appendChild(inst("Button / Primary", { Content: "Download", State: s === "Empty" ? "Disabled" : "Default" }, { name: "Button / Download Logs" }));
  asHug(c).appendChild(t);
}]), { note: "scrolls internally and pins to the newest entry; Copied reverts after 2 s" });
variants("Logs Compact", `${UI}LoggerView.swift:197`, ["Collapsed", "Expanded"].map(s => [{ State: s }, c => {
  const col = F("Logs", { dir: "V", gap: 8, w: 404 });
  const top = F("Top", { dir: "H", align: "CENTER" }, [T("View and copy application logs for troubleshooting.", "caption", "mutedForeground")]);
  col.appendChild(top); grow(top); addSpacer(top);
  top.appendChild(F("Button / View Logs", { dir: "H", gap: 6, pad: [8, 12], align: "CENTER" }, [T(s === "Collapsed" ? "View Logs" : "Hide Logs", "caption"), I(s === "Collapsed" ? "chevron.down" : "chevron.up", 10)]));
  if (s === "Expanded") col.appendChild(inst("Log Table", { State: "Entries" }));
  asHug(c).appendChild(col);
}]), { note: "LoggerView(embeddedInSettings: false); not used by any screen today" });
variants("About / Link Row", `${UI}AboutView.swift:106`, states(["Default", "Pressed", "Disabled"], (c, s) => {
  const r = F("Link Row", { dir: "H", pad: [12, "lg"], gap: "md", w: 404, align: "CENTER" }, [I("chevron.left.forwardslash.chevron.right", 15, "primary"), T("View on GitHub", "body", "foreground", { weight: "Medium", name: "Title" })]);
  addSpacer(r); r.appendChild(I("arrow.up.right", 10, "mutedForeground"));
  if (s === "Pressed") pressed(r); if (s === "Disabled") r.opacity = 0.45; asHug(c).appendChild(r);
}));
variants("About / App Icon", `${UI}AboutView.swift:16`, [[{ State: "Default" }, c => {
  const f = F("App Icon", { w: 64, h: 64, r: 16, fill: ["primary", 0.12] }); const im = imageRect("Icon", "appicon", 48, 48, 10, "FIT"); f.appendChild(im); im.x = 8; im.y = 8;
  c.appendChild(f); c.resize(64, 64);
}]]);
variants("About / First Launch Help", `${UI}AboutView.swift:67`, [[{ State: "Default" }, c => {
  const f = F("First launch help", { dir: "V", gap: "sm", pad: "lg", w: 404, r: "lg", fill: ["card", 0.92], stroke: ["border", 0.35] }, [T("First launch help", "section")]);
  for (const [txt, mono] of [["Lively lives in the menu bar (top-right). There is no Dock icon.", false], ["If macOS blocks the app after download, run once in Terminal:", false],
    ["xattr -dr com.apple.quarantine /Applications/Lively.app", true], ["Or right-click Lively.app → Open, then confirm. Prefer the DMG: drag Lively into Applications.", false]]) {
    if (mono) { const box = F("Command", { dir: "H", pad: "sm", r: "sm", fill: ["controlFill"] }, [T(txt, "mono")]); f.appendChild(box); grow(box); }
    else f.appendChild(wrapFill(T(txt, "footnote", "mutedForeground")));
  }
  asHug(c).appendChild(f);
}]]);
variants("Welcome / Bullet", `${UI}WelcomeSheet.swift:85`, [["Film", "film", "Drop an MP4, MOV, or M4V (H.264 / HEVC) onto a display card."], ["Displays", "display.2", "Each monitor gets its own wallpaper. Switch Spaces for more."],
  ["Menu bar", "menubar.rectangle", "Find Lively in the menu bar — it stays out of the Dock."]].map(([k, icon, txt]) => [{ Bullet: k }, c => {
  const r = F("Bullet", { dir: "H", gap: "sm", w: 372, align: "MIN" }, [I(icon, 14, "primary")]); const t = T(txt, "caption", "foreground", { name: "Text" });
  r.appendChild(t); t.layoutGrow = 1; t.textAutoResize = "HEIGHT"; asHug(c).appendChild(r);
}]));
variants("Welcome Sheet", `${UI}WelcomeSheet.swift:5`, [[{ State: "Default" }, c => {
  const s = F("Welcome Sheet", { dir: "V", gap: "lg", pad: "xl", w: 420, r: "lg", fill: ["card"], stroke: ["border", 0.45], effects: [shadow("Shadow/color", 1, 16, 8)] });
  const icon = imageRect("App Icon", "appicon", 48, 48, 10, "FIT");
  s.appendChild(F("Header", { dir: "H", gap: "md", align: "CENTER" }, [icon, F("Text", { dir: "V", gap: 2 }, [T("Welcome to Lively", "title"),
    T("Video wallpapers for every display on your Mac.", "caption", "mutedForeground")])]));
  const bl = F("Bullets", { dir: "V", gap: "sm" }, ["Film", "Displays", "Menu bar"].map(k => inst("Welcome / Bullet", { Bullet: k })));
  s.appendChild(bl);
  const act = F("Actions", { dir: "H", gap: "sm", align: "CENTER" }, [inst("Button / Text", { Tone: "Muted" }, { name: "Button / Not now", text: { Label: "Not now" } })]);
  s.appendChild(act); grow(act); addSpacer(act);
  act.appendChild(inst("Button / Primary", { Content: "Text" }, { name: "Button / Choose a Video…" }));
  asHug(c).appendChild(s);
}]], { note: "modal over the popover with a black 28 % scrim; Esc = Not now" });

// -- library window parts
variants("Library Card", `${UI}LibraryView.swift:290`, ["Default", "Hover", "All displays", "File missing"].map(s => [{ State: s }, c => {
  const missing = s === "File missing";
  const card = F("Library Card", { dir: "V", gap: "sm", w: 240, r: "md", fill: ["controlFill"], stroke: ["border", 0.45], clip: true });
  const top = F("Preview", { w: 240, h: 140, clip: true, fill: ["controlFill"] });
  if (!missing) top.appendChild(imageRect("Frame", "clip:Ocean Drift", 240, 140));
  else { const f = I("film", 26, "mutedForeground"); top.appendChild(f); f.x = 107; f.y = 57; }
  const scrim = R("Scrim", 240, 140, ["foreground", s === "Hover" ? 0.38 : 0.22]); top.appendChild(scrim);
  const btns = F("Actions", { dir: "H", gap: "md", align: "CENTER" });
  if (!missing) btns.appendChild(inst("Button / Library Overlay", { Action: "Apply", State: s === "Hover" ? "Hover" : "Default" }, { name: "Button / Apply overlay" }));
  btns.appendChild(inst("Button / Library Overlay", { Action: "Remove", State: s === "Hover" ? "Hover" : "Default" }, { name: "Button / Remove overlay" }));
  top.appendChild(btns); btns.x = (240 - btns.width) / 2; btns.y = 50;
  card.appendChild(top);
  const info = F("Info", { dir: "V", gap: "xs", pad: [0, "md", "md", "md"] }, [T(missing ? "Forest Mist" : "Ocean Drift", "body", "foreground", { weight: "Semi Bold", name: "Name" })]);
  card.appendChild(info); grow(info);
  const acts = F("Row", { dir: "H", gap: "md", align: "CENTER" }); info.appendChild(acts); grow(acts);
  if (missing) acts.appendChild(T("File missing", "footnote", "destructive"));
  else {
    acts.appendChild(inst("Button / Text", { Tone: "Primary" }, { name: "Button / Apply", text: { Label: "Apply" } }));
    if (s === "All displays") acts.appendChild(inst("Button / Text", { Tone: "Muted" }, { name: "Button / All displays", text: { Label: "All displays" } }));
  }
  addSpacer(acts);
  acts.appendChild(inst("Button / Text", { Tone: "Destructive" }, { name: "Button / Remove", text: { Label: "Remove" } }));
  asHug(c).appendChild(card);
}]), { note: "All displays only with 2+ displays; actions stay visible (scrim never hides them)" });
variants("Target Screen Picker", `${UI}LibraryView.swift:70`, [[{ State: "Default" }, c => {
  asHug(c).appendChild(F("Target Screen", { dir: "H", gap: "sm", pad: ["sm", "md"], h: 32, r: "sm", fill: ["controlFill"], stroke: ["border", 0.45], align: "CENTER" },
    [T("Target Screen:", "caption", "mutedForeground"), inst("Control / Popup", {}, { name: "Popup / Target Screen", text: { Label: "Display 1 · Built-in Display" } })]));
}]], { note: "only with 2+ displays" });
variants("Empty State / Library", `${UI}LibraryView.swift:126`, [[{ State: "Default" }, c => {
  asHug(c).appendChild(F("Empty", { dir: "V", gap: "md", w: 752, align: "CENTER" }, [I("square.stack.3d.up", 26, "mutedForeground"), T("No wallpapers yet", "section"),
    T("Add MP4, MOV, or M4V files to build a reusable library. Apply any of them to a display without re-importing.", "caption", "mutedForeground", { w: 360, align: "CENTER" }),
    inst("Button / Primary", { Content: "Text" }, { name: "Button / Add Your First Wallpaper", text: { Label: "Add Your First Wallpaper" } })]));
}]]);

// -- system surfaces (drawn from code, not captured)
variants("Menu Bar / Status Item", `Sources/LivelyApp/main.swift:64`, ["Default", "Open"].map(s => [{ State: s }, c => {
  asHug(c).appendChild(F("Status Item", { dir: "H", w: 28, h: 22, r: 4, fill: s === "Open" ? ["foreground", 0.12] : null, align: "CENTER", justify: "CENTER" }, [I("play.tv.fill", 15, "foreground")]));
}]), { note: "template SF Symbol play.tv.fill; tooltip “Lively — video wallpapers”; click toggles the popover" });
variants("Overlay / Scrim", `${UI}SettingsContainerView.swift:61`, [[{ State: "Default" }, c => { c.appendChild(R("Scrim", 620, 580, ["System/black", 0.28])); c.resize(620, 580); }]]);
function alertBox(title, message, buttons) {
  const a = F("Alert", { dir: "V", gap: 10, pad: 20, w: 260, r: 14, fill: ["card"], stroke: ["border", 0.6], align: "CENTER", effects: [shadow("System/black", 0.3, 30, 12)] },
    [imageRect("App Icon", "appicon", 56, 56, 12, "FIT"), T(title, "body", "foreground", { weight: "Bold", align: "CENTER", w: 220, name: "Title" })]);
  if (message) a.appendChild(T(message, "footnote", "foreground", { align: "CENTER", w: 220, name: "Message", size: 11 }));
  const bs = F("Buttons", { dir: "V", gap: 6, pad: [6, 0, 0, 0] });
  a.appendChild(bs); grow(bs);
  for (const [label, kind] of buttons) {
    const b = F(`Button / ${label}`, { dir: "H", h: 28, r: 7, fill: kind === "default" ? ["System/accent"] : ["foreground", 0.08], align: "CENTER", justify: "CENTER" },
      [T(label, "body", kind === "default" ? "System/white" : kind === "destructive" ? "destructive" : "foreground", { weight: "Medium" })]);
    bs.appendChild(b); grow(b);
  }
  return a;
}
variants("Dialog / Alert", `${UI}ScreenCardView.swift:648 (NSAlert), PreferencesView.swift:293, ScreenCardView.swift:207, LibraryView.swift:424, 436`, [
  ["Remove wallpaper", "Remove wallpaper?", "This removes the assigned video configuration from this Space.", [["Remove", "default"], ["Cancel", "cancel"]]],
  ["Reset Data", "Reset Data?", "This removes every wallpaper assignment and the videos saved in your Library, and restores preferences to defaults. Your original video files are not touched. This cannot be undone.", [["Reset Data", "destructive"], ["Cancel", "cancel"]]],
  ["Apply to all displays", "Apply this wallpaper to every connected display?", null, [["Apply to All Displays", "default"], ["Cancel", "cancel"]]],
  ["Remove from library", "Remove from library?", "This deletes the saved copy of Ocean Drift from your library. Your original video file is not touched.", [["Remove", "destructive"], ["Cancel", "cancel"]]],
].map(([k, t, m, b]) => [{ Kind: k }, c => asHug(c).appendChild(alertBox(t, m, b))]), { note: "system alert chrome (AppKit), drawn from code; titles, messages and button roles are the app's" });
function panel(message, prompt, files, multi) {
  const p = F("Open Panel", { dir: "V", w: 520, r: 12, fill: ["card"], stroke: ["border", 0.6], clip: true, effects: [shadow("System/black", 0.3, 30, 12)] });
  const bar = F("Message", { dir: "H", pad: [10, 16], fill: ["foreground", 0.04] }, [T(message, "caption", "mutedForeground", { name: "Message" })]); p.appendChild(bar); grow(bar);
  const list = F("Files", { dir: "V", pad: [8, 12], gap: 2 }); p.appendChild(list); grow(list);
  files.forEach((f, i) => { const r = F(`File / ${f}`, { dir: "H", gap: 8, pad: [5, 8], r: 5, fill: i === 0 || (multi && i === 1) ? ["System/accent", 0.85] : null, align: "CENTER" },
    [I("film", 13, i === 0 || (multi && i === 1) ? "System/white" : "mutedForeground"), T(f, "body", i === 0 || (multi && i === 1) ? "System/white" : "foreground")]); list.appendChild(r); grow(r); });
  const foot = F("Buttons", { dir: "H", gap: 8, pad: [12, 16], align: "CENTER" }); p.appendChild(foot); grow(foot); addSpacer(foot);
  for (const [l, k] of [["Cancel", "cancel"], [prompt, "default"]]) foot.appendChild(F(`Button / ${l}`, { dir: "H", pad: [4, 14], h: 24, r: 6, fill: k === "default" ? ["System/accent"] : ["foreground", 0.08], align: "CENTER" },
    [T(l, "body", k === "default" ? "System/white" : "foreground", { weight: "Medium" })]));
  return p;
}
variants("System / Open Panel", `${UI}ScreenCardView.swift:663, LibraryView.swift:195`, [
  ["Choose video", "Choose a video wallpaper", "Select", false], ["Add to library", "Choose video files to add to your reusable library", "Add", true],
].map(([k, m, pr, multi]) => [{ Use: k }, c => asHug(c).appendChild(panel(m, pr, ["Ocean Drift.mp4", "Aurora Loop.mov", "City Rain.mp4", "Forest Mist.m4v"], multi))]),
  { note: "NSOpenPanel (system UI, drawn from code): MP4 / MOV / M4V; Add allows multiple selection" });
variants("System / Save Panel", `${UI}LoggerView.swift:242`, [[{ State: "Default" }, c => {
  const p = F("Save Panel", { dir: "V", gap: 10, pad: 16, w: 420, r: 12, fill: ["card"], stroke: ["border", 0.6], effects: [shadow("System/black", 0.3, 30, 12)] });
  const n = F("Name", { dir: "H", gap: 8, align: "CENTER" }, [T("Save As:", "body", "mutedForeground"), F("Field", { dir: "H", pad: [4, 8], w: 280, r: 5, stroke: ["border", 1] }, [T("lively-logs-20261130-215055.txt", "body")])]);
  p.appendChild(n);
  const foot = F("Buttons", { dir: "H", gap: 8, align: "CENTER" }); p.appendChild(foot); grow(foot); addSpacer(foot);
  for (const [l, k] of [["Cancel", "cancel"], ["Save", "default"]]) foot.appendChild(F(`Button / ${l}`, { dir: "H", pad: [4, 14], h: 24, r: 6, fill: k === "default" ? ["System/accent"] : ["foreground", 0.08], align: "CENTER" },
    [T(l, "body", k === "default" ? "System/white" : "foreground", { weight: "Medium" })]));
  asHug(c).appendChild(p);
}]], { note: "NSSavePanel (system UI, drawn from code); writes the redacted diagnostics report" });
compPage.setPluginData("bottom", String(setY));

// ================================================================ STATES
const statesPage = page("States");
{
  const t = T("States", "title", "foreground", { name: "Title", size: 32, literal: "#1D1D1F" }); t.x = 48; t.y = 48; statesPage.appendChild(t);
  const s = T("One row per component set: every variant and state as an instance, light on the left half of each row and dark on the right. " +
    "Instances follow the Components page and the colour variables.", "body", "mutedForeground", { name: "Subtitle", size: 14, w: 1400, literal: "#6E6E73" });
  s.x = 48; s.y = 100; statesPage.appendChild(s);
  let y = 170;
  for (const [name, entry] of Object.entries(SETS)) {
    const row = F(`States / ${name}`, { dir: "V", gap: 12 });
    row.appendChild(T(`${name}  ·  ${entry.source}`, "section", "foreground", { size: 14, name: "Row label", literal: "#1D1D1F" }));
    const modes = F("Modes", { dir: "H", gap: 32 });
    for (const mode of ["light", "dark"]) {
      const box = F(`${name} / ${mode}`, { dir: "H", gap: 20, pad: 20, r: 12, fill: ["background"], stroke: ["border"], align: "MIN" });
      for (const props of entry.list) {
        const cell = F(`State / ${Object.values(props).join(" / ")}`, { dir: "V", gap: 6 });
        cell.appendChild(inst(name, props, { name: `${name} / ${Object.values(props).join(" / ")}` }));
        cell.appendChild(T(Object.values(props).join(" · "), "footnote", "mutedForeground", { size: 11, name: "Caption" }));
        box.appendChild(cell);
      }
      applyMode(box, mode);
      if (box.width > 1700) { box.layoutWrap = "WRAP"; box.primaryAxisSizingMode = "FIXED"; box.resize(1700, box.height); box.counterAxisSpacing = 20; box.counterAxisSizingMode = "AUTO"; }
      modes.appendChild(box);
    }
    if (modes.width > 1800) { modes.layoutMode = "VERTICAL"; }
    row.appendChild(modes);
    statesPage.appendChild(row); row.x = 48; row.y = y;
    y += row.height + 48;
  }
}

// ================================================================ SCREENS
const screensPage = page("Screens");
const SCREEN = {};  // name -> light frame (component)
const POP = { w: 620, h: 580 };
function popoverFrame(name, mode) {
  const f = F(name, { dir: "V", w: POP.w, h: POP.h, fill: ["background"], clip: true });
  f.setPluginData("mode", mode);
  // GlassEffect(.headerView, withinWindow) at 55 % over windowBackground (SettingsContainerView.swift:84-90)
  return f;
}
function chrome(tab, paused) {
  const c = F("Top chrome", { dir: "H", gap: "md", pad: ["lg", "lg", "md", "lg"], align: "CENTER" });
  c.appendChild(F("Tabs", { dir: "H", gap: "xs" }, [inst("Tab / Primary", { Tab: "Displays", State: tab === "Displays" ? "Selected" : "Unselected" }, { name: "Tab / Displays" }),
    inst("Tab / Primary", { Tab: "Settings", State: tab === "Settings" ? "Selected" : "Unselected" }, { name: "Tab / Settings" })]));
  return c;
}
function finishChrome(f, c, paused) {
  f.appendChild(c); grow(c); addSpacer(c);
  c.appendChild(F("Actions", { dir: "H", gap: "sm" }, [inst("Button / Capsule", { Action: paused ? "Resume" : "Pause" }, { name: paused ? "Button / Resume" : "Button / Pause" }),
    inst("Button / Capsule", { Action: "Quit" }, { name: "Button / Quit" })]));
}
// displaysScreen(o): o.banners [kinds], o.tip, o.cards [card states], o.multi, o.empty ("No displays"|"Detecting"), o.footer
function displaysScreen(name, mode, o = {}) {
  const f = popoverFrame(name, mode);
  finishChrome(f, chrome("Displays"), o.paused);
  for (const k of o.banners || []) { const b = inst("Banner / Status", { Kind: k }, { name: `Banner / ${k}` }); f.appendChild(b); grow(b); }
  const body = F("Displays", { dir: "V", gap: "xl", pad: [12, "xl", "xl", "xl"] }); f.appendChild(body); grow(body);
  if (o.tip) body.appendChild(inst("Banner / Tip", {}, { name: "Banner / Tip" }));
  if (o.empty) body.appendChild(inst("Empty State / Displays", { State: o.empty }, { name: `Empty State / ${o.empty}` }));
  else {
    const list = F("Screens", { dir: "V", gap: "md" });
    (o.cards || ["Empty"]).forEach((s, i) => list.appendChild(inst("Screen Card", { State: s }, { name: `Screen Card / Display ${i + 1}`,
      text: i === 1 ? { Index: "Display 2", "Display name": "Studio Display" } : {} })));
    list.appendChild(inst("Library Entry", {}, { name: "Button / Wallpaper Library" }));
    body.appendChild(list);
  }
  body.appendChild(inst("Divider", { Width: "Full" }));
  if (o.footer !== false) body.appendChild(inst("Metrics Footer"));
  for (const extra of o.overlay || []) extra(f);
  return f;
}
function overlayDialog(kind) { return f => { const s = inst("Overlay / Scrim", {}, { name: "Scrim" }); f.appendChild(s); abs(s, 0, 0);
  const d = inst("Dialog / Alert", { Kind: kind }, { name: `Dialog / ${kind}` }); f.appendChild(d); abs(d, (POP.w - d.width) / 2, 120); }; }
function overlayPanel(use) { return f => { const s = inst("Overlay / Scrim", {}, { name: "Scrim" }); f.appendChild(s); abs(s, 0, 0); s.resize(f.width, f.height);
  const d = inst("System / Open Panel", { Use: use }, { name: `Panel / ${use}` }); f.appendChild(d); abs(d, (f.width - d.width) / 2, 90); }; }
function settingsScreen(name, mode, section, build) {
  const f = popoverFrame(name, mode);
  finishChrome(f, chrome("Settings"), false);
  const row = F("Preferences", { dir: "H" }); f.appendChild(row); grow(row, true, true);
  const side = F("Sidebar", { dir: "V", gap: 2, pad: ["md", "sm"], w: 152, fill: ["controlFill", 0.55] });
  for (const [title] of SECTIONS) side.appendChild(inst("Sidebar Row / Section", { Section: title, State: title === section ? "Selected" : "Unselected" }, { name: `Sidebar / ${title}` }));
  row.appendChild(side); side.layoutSizingVertical = "FILL";
  row.appendChild(R("Divider", 1, 10, ["border"])); row.children[1].layoutSizingVertical = "FILL";
  const pane = F("Pane", { dir: "V", gap: "lg" }); row.appendChild(pane); pane.layoutGrow = 1; pane.layoutSizingVertical = "FILL";
  const ph = inst("Pane Header", {}, { name: "Pane Header", text: { Title: section, Subtitle: { General: "Configure how Lively behaves on your Mac.",
    Playback: "Balance visual quality against CPU and battery usage.", "Screen Setup": "Assign and preview wallpapers across your displays.",
    Logs: "View and export application logs.", About: "Version info and project links." }[section] } });
  pane.appendChild(ph); pane.itemSpacing = 0;
  const content = F("Content", { dir: "V", gap: "lg", pad: [0, "lg", "lg", "lg"] }); pane.appendChild(content); grow(content);
  build(content, f);
  return f;
}
function card(rows) { const c = F("Card / Settings", { dir: "V", pad: ["sm", "lg"], r: "lg", fill: ["controlFill"], stroke: ["border", 0.55] });
  rows.forEach((r, i) => { if (i) c.appendChild(inst("Divider", { Width: "Card" })); c.appendChild(r); }); return c; }
const toggleRow = (title, sub, on) => inst("Settings Row / Toggle", { Value: on ? "On" : "Off" }, { name: `Toggle / ${title}`, text: { Title: title, Subtitle: sub } });
const pickerRow = (title, sub, val) => inst("Settings Row / Picker", {}, { name: `Picker / ${title}`, text: { Title: title, Subtitle: sub, Label: val } });
function generalPane(o = {}) { return content => {
  const rows = [toggleRow("Launch at Login", "Start Lively automatically when you log in.", false), toggleRow("Start Minimized", "Launch Lively in the background.", true),
    toggleRow("Pause on Battery", "Pause wallpapers when battery is at or below your threshold.", !!o.battery)];
  if (o.battery) rows.push(inst("Settings Row / Slider", {}, { name: "Slider / Pause below" }));
  rows.push(inst("Settings Row / Note"), pickerRow("Appearance", "Light, Dark, or match your Mac’s system setting.", "System"),
    toggleRow("Check for Updates", "Check GitHub Releases in the background and show a banner when a newer version is available.", !!o.updates));
  if (o.error) content.appendChild(inst("Banner / Error", { Dismissible: "No" }, { name: "Banner / Error" }));
  content.appendChild(card(rows));
  if (o.loginError) content.appendChild(T("Launch at login could not be updated. The app may need to be signed for distribution.", "footnote", "destructive", { name: "Launch at login error", w: 404 }));
  content.appendChild(card([inst("Settings Row / Reset Data", {}, { name: "Reset Data" })]));
}; }
function libraryScreen(name, mode, o = {}) {
  const f = F(name, { dir: "V", w: 800, h: 628, fill: ["background"], clip: true, r: 10, stroke: ["border"] });
  f.setPluginData("mode", mode);
  const tb = F("Title bar", { dir: "H", pad: [0, 12], gap: 8, h: 28, fill: ["controlFill", 0.6], align: "CENTER" });
  for (const col of ["#FF5F57", "#FEBC2E", "#28C840"]) { const d = figma.createEllipse(); d.resize(12, 12); d.fills = [{ type: "SOLID", color: hexc(col) }]; d.name = "Traffic light"; tb.appendChild(d); }
  f.appendChild(tb); grow(tb);
  const tt = T("Wallpaper Library", "body", "mutedForeground", { weight: "Semi Bold", name: "Window title" }); tb.appendChild(tt); abs(tt, 340, 6);
  const body = F("Library", { dir: "V", gap: "xl", pad: "xl" }); f.appendChild(body); grow(body, true, true);
  const head = F("Header", { dir: "H", align: "MAX", gap: "sm" }, [F("Title", { dir: "V", gap: "xs" }, [T("Wallpaper Library", "title"), T("Add videos once and reuse them on any display or Space.", "body", "mutedForeground")])]);
  body.appendChild(head); grow(head); addSpacer(head);
  if (o.multi) head.appendChild(inst("Target Screen Picker", {}, { name: "Picker / Target Screen" }));
  head.appendChild(inst("Button / Primary", { Content: "Plus" }, { name: "Button / Add Wallpaper" }));
  if (o.error) { const e = inst("Banner / Error", { Dismissible: "Yes" }, { name: "Banner / Add error" }); body.appendChild(e); grow(e); }
  if (!o.items) { const e = inst("Empty State / Library", {}, { name: "Empty State / Library" }); body.appendChild(e); }
  else {
    const grid = F("Grid", { dir: "H", gap: "lg" }); grid.layoutWrap = "WRAP"; grid.counterAxisSpacing = SP.lg;
    body.appendChild(grid); grow(grid);
    o.items.forEach(([nm, st, clip]) => { const c = inst("Library Card", { State: st }, { name: `Library Card / ${nm}`, text: { Name: nm } });
      const fr = c.findOne(n => n.name === "Frame"); if (fr && clip) { const h = imageHash(`clip:${clip}`); if (h) fr.fills = [{ type: "IMAGE", imageHash: h, scaleMode: "FILL" }]; }
      grid.appendChild(c); });
  }
  for (const extra of o.overlay || []) extra(f);
  return f;
}
function libDialog(kind) { return f => { const s = R("Scrim", 800, 628, ["System/black", 0.28]); s.name = "Scrim"; f.appendChild(s); abs(s, 0, 0);
  const d = inst("Dialog / Alert", { Kind: kind }, { name: `Dialog / ${kind}` }); f.appendChild(d); abs(d, (800 - d.width) / 2, 140); }; }
const LIB_ITEMS_MULTI = [["Ocean Drift", "All displays", "Ocean Drift"], ["Aurora Loop", "All displays", "Aurora Loop"], ["City Rain", "All displays", "City Rain"], ["Forest Mist", "File missing"], ["Dune Sunset", "All displays", "Dune Sunset"]];
const LIB_ITEMS_ONE = [["Ocean Drift", "Default", "Ocean Drift"], ["Aurora Loop", "Default", "Aurora Loop"], ["City Rain", "Default", "City Rain"]];
function menuBarScreen(name, mode, open) {
  const f = F(name, { dir: "V", w: 620, h: open ? 200 : 64, fill: ["background"], clip: true });
  f.setPluginData("mode", mode);
  const bar = F("Menu bar", { dir: "H", pad: [0, 12], gap: 14, h: 24, fill: ["card", 0.85], align: "CENTER" }, [T("Finder", "body", "foreground", { weight: "Bold" }), T("File", "body"), T("Edit", "body"), T("View", "body")]);
  f.appendChild(bar); grow(bar); addSpacer(bar);
  bar.appendChild(inst("Menu Bar / Status Item", { State: open ? "Open" : "Default" }, { name: "Status Item / Lively" }));
  bar.appendChild(T("Mon 9:41 AM", "body", "foreground", { name: "Clock" }));
  const tip = F("Tooltip", { dir: "H", pad: [3, 8], r: 4, fill: ["card"], stroke: ["border"] }, [T("Lively — video wallpapers", "footnote")]);
  if (!open) { f.appendChild(tip); abs(tip, 420, 30); }
  else { const note = T("Click toggles the 620 × 580 popover (NSPopover, transient, below the status item).", "caption", "mutedForeground", { name: "Note", w: 560 }); f.appendChild(note); abs(note, 24, 60); }
  return f;
}
function desktopScreen(name, mode) {
  const f = F(name, { w: 756, h: 491, fill: ["System/black"], clip: true });
  f.setPluginData("mode", mode);
  const v = imageRect("Wallpaper video", mode === "dark" ? "clip:City Rain" : "clip:Aurora Loop", 756, 491); f.appendChild(v);
  const bar = F("Menu bar", { dir: "H", pad: [0, 10], gap: 12, w: 756, h: 20, fill: ["card", 0.6], align: "CENTER" }, [T("Finder", "footnote", "foreground", { weight: "Bold" })]);
  f.appendChild(bar); addSpacer(bar); bar.appendChild(inst("Menu Bar / Status Item", {}, { name: "Status Item / Lively" }));
  const n = T("WallpaperWindow: borderless, below desktop icons, one per display; plays the assigned clip muted and looping (Light & Dark follows appearance).", "footnote", "System/white", { name: "Note", w: 420 });
  f.appendChild(n); n.x = 16; n.y = 440;
  return f;
}

// Screen spec: [name, builder(mode, name), render name or null, source, note]
const S = [];
const scr = (name, build, render, source, note) => S.push({ name, build, render, source, note });
scr("Screen / Menu bar / Status item", (m, n) => menuBarScreen(n, m, false), null, "Sources/LivelyApp/main.swift:64", "AppKit status item; drawn from code");
scr("Screen / Menu bar / Popover open", (m, n) => menuBarScreen(n, m, true), null, "Sources/LivelyApp/main.swift:113", "drawn from code");
scr("Screen / Popover / Welcome", (m, n) => displaysScreen(n, m, { tip: false, overlay: [f => { const s = inst("Overlay / Scrim", {}, { name: "Scrim" }); f.appendChild(s); abs(s, 0, 0);
  const w = inst("Welcome Sheet", {}, { name: "Welcome Sheet" }); f.appendChild(w); abs(w, 100, 130); }] }), "screen-popover-welcome", UI + "SettingsContainerView.swift:61");
scr("Screen / Displays / First run tip", (m, n) => displaysScreen(n, m, { tip: true, footer: false }), "screen-displays-first-run-tip", UI + "DisplaysView.swift:21");
scr("Screen / Displays / Empty", (m, n) => displaysScreen(n, m, { footer: false }), "screen-displays-empty", UI + "DisplaysView.swift:79");
scr("Screen / Displays / Choose a video", (m, n) => displaysScreen(n, m, { footer: false, overlay: [overlayPanel("Choose video")] }), null, UI + "ScreenCardView.swift:663", "system panel drawn from code");
scr("Screen / Displays / Drop target", (m, n) => displaysScreen(n, m, { cards: ["Targeted"], footer: false }), null, UI + "ScreenCardView.swift:724", "private drag state; drawn from code");
scr("Screen / Displays / Validating", (m, n) => displaysScreen(n, m, { cards: ["Validating"], footer: false }), null, UI + "ScreenCardView.swift:708", "private state; drawn from code");
scr("Screen / Displays / Invalid video", (m, n) => displaysScreen(n, m, { cards: ["Invalid video"], footer: false }), null, UI + "ScreenCardView.swift:614", "private state; drawn from code");
scr("Screen / Displays / Playing", (m, n) => displaysScreen(n, m, { cards: ["Playing"] }), null, UI + "ScreenCardView.swift:573", "just assigned: sticky Playing banner and Spaces tip (private state; drawn from code)");
scr("Screen / Displays / Assigned", (m, n) => displaysScreen(n, m, { cards: ["Assigned"] }), "screen-displays-assigned", UI + "ScreenCardView.swift:61");
scr("Screen / Displays / Assigned · Sound on", (m, n) => displaysScreen(n, m, { cards: ["Assigned (sound on)"] }), "screen-displays-assigned-sound", UI + "ScreenCardView.swift:454");
scr("Screen / Displays / Another Space", (m, n) => { const f = displaysScreen(n, m, { cards: ["Empty"] }); const t = T("Space 2 (after Control + →): each Space has its own key, so the card starts empty.", "footnote", "primary", { name: "Annotation", w: 572 }); f.appendChild(t); abs(t, 24, 548); return f; },
  "screen-displays-empty", "Sources/Lively/Logic/SpaceMonitor.swift:94", "same view after a Space switch");
scr("Screen / Displays / Multiple displays", (m, n) => displaysScreen(n, m, { cards: ["Assigned", "Empty"] }), "screen-displays-multi", UI + "DisplaysView.swift:89");
scr("Screen / Displays / Playing on 2 displays", (m, n) => displaysScreen(n, m, { cards: ["Playing (2+ displays)", "Empty"] }), null, UI + "ScreenCardView.swift:297", "Apply to All appears with 2+ displays (drawn from code)");
scr("Screen / Displays / Apply to all", (m, n) => displaysScreen(n, m, { cards: ["Playing (2+ displays)", "Empty"], overlay: [overlayDialog("Apply to all displays")] }), null, UI + "ScreenCardView.swift:207", "confirmation dialog; drawn from code");
scr("Screen / Displays / All displays assigned", (m, n) => displaysScreen(n, m, { cards: ["Assigned", "Assigned"] }), null, UI + "ScreenCardView.swift:605", "after Apply to All Displays");
scr("Screen / Displays / Light & Dark · One video", (m, n) => displaysScreen(n, m, { cards: ["Light & Dark (one video)"] }), "screen-displays-light-dark-half", UI + "ScreenCardView.swift:81");
scr("Screen / Displays / Light & Dark", (m, n) => displaysScreen(n, m, { cards: ["Light & Dark"] }), "screen-displays-light-dark", UI + "ScreenCardView.swift:114");
scr("Screen / Displays / File missing", (m, n) => displaysScreen(n, m, { cards: ["File missing"] }), "screen-displays-missing-file", UI + "ScreenCardView.swift:240");
scr("Screen / Displays / Remove wallpaper", (m, n) => displaysScreen(n, m, { cards: ["Assigned"], overlay: [overlayDialog("Remove wallpaper")] }), null, UI + "ScreenCardView.swift:648", "NSAlert; drawn from code");
scr("Screen / Displays / Paused", (m, n) => displaysScreen(n, m, { cards: ["Assigned"], paused: true, banners: ["Paused"] }), "screen-displays-paused", UI + "SettingsContainerView.swift:263");
scr("Screen / Displays / Update available", (m, n) => displaysScreen(n, m, { cards: ["Assigned"], banners: ["Update"] }), null, UI + "SettingsContainerView.swift:281", "needs a GitHub response; drawn from code");
scr("Screen / Displays / Mac running hot", (m, n) => displaysScreen(n, m, { cards: ["Assigned"], banners: ["Thermal"] }), null, UI + "SettingsContainerView.swift:249", "thermal state is read from the Mac; drawn from code");
scr("Screen / Displays / Battery pause", (m, n) => displaysScreen(n, m, { cards: ["Assigned"], banners: ["Battery"] }), null, UI + "SettingsContainerView.swift:255", "battery state is read from the Mac; drawn from code");
scr("Screen / Displays / Battery forced pause", (m, n) => displaysScreen(n, m, { cards: ["Assigned"], banners: ["Update", "Battery forced"] }), null, UI + "SettingsContainerView.swift:274", "drawn from code; shows two stacked banners");
scr("Screen / Displays / Detecting", (m, n) => displaysScreen(n, m, { empty: "Detecting" }), "screen-displays-detecting", UI + "DisplaysView.swift:139");
scr("Screen / Displays / No displays", (m, n) => displaysScreen(n, m, { empty: "No displays" }), "screen-displays-no-displays", UI + "DisplaysView.swift:114");
scr("Screen / Settings / General", (m, n) => settingsScreen(n, m, "General", generalPane()), "screen-settings-general", UI + "PreferencesView.swift:201", "render is the pane only (tab state is private)");
scr("Screen / Settings / General · Pause on Battery", (m, n) => settingsScreen(n, m, "General", generalPane({ battery: true })), "screen-settings-general-battery", UI + "PreferencesView.swift:224");
scr("Screen / Settings / General · Updates on", (m, n) => settingsScreen(n, m, "General", generalPane({ updates: true })), null, UI + "PreferencesView.swift:241", "Check for Updates on");
scr("Screen / Settings / General · Launch at login error", (m, n) => settingsScreen(n, m, "General", generalPane({ loginError: true })), null, UI + "PreferencesView.swift:248", "SMAppService failure; drawn from code");
scr("Screen / Settings / General · Save error", (m, n) => settingsScreen(n, m, "General", generalPane({ error: true })), null, UI + "PreferencesView.swift:152", "ConfigStore error banner; drawn from code");
scr("Screen / Settings / Reset Data", (m, n) => { const f = settingsScreen(n, m, "General", generalPane()); overlayDialog("Reset Data")(f); return f; }, null, UI + "PreferencesView.swift:293", "alert; drawn from code");
scr("Screen / Settings / Playback", (m, n) => settingsScreen(n, m, "Playback", content => {
  content.appendChild(card([pickerRow("Playback Quality", "Choose the balance between quality and performance.", "High Quality"),
    pickerRow("Loop Behavior", "Loop continuously, or play once and freeze on the last frame.", "Loop"),
    toggleRow("Hardware Decoding", "Use the GPU when available. Turn off to reduce GPU load.", true), pickerRow("Max Resolution", "Cap decode resolution for cooler, quieter playback.", "Match Source")]));
  content.appendChild(T("Best image quality. Uses more CPU and battery.", "footnote", "mutedForeground", { name: "Quality detail" }));
}), "screen-settings-playback", UI + "PreferencesView.swift:342");
scr("Screen / Settings / Screen Setup", (m, n) => settingsScreen(n, m, "Screen Setup", c => c.appendChild(inst("Screen Setup Map", { State: "Displays" }, { name: "Screen Setup Map" }))), "screen-settings-screen-setup", UI + "PreferencesView.swift:388");
scr("Screen / Settings / Screen Setup · No displays", (m, n) => settingsScreen(n, m, "Screen Setup", c => c.appendChild(inst("Screen Setup Map", { State: "No displays" }, { name: "Screen Setup Map" }))), "screen-settings-screen-setup-empty", UI + "ScreenSetupPreviewView.swift:53");
scr("Screen / Settings / Logs", (m, n) => settingsScreen(n, m, "Logs", c => c.appendChild(inst("Log Table", { State: "Entries" }, { name: "Log Table" }))), "screen-settings-logs", UI + "PreferencesView.swift:407");
scr("Screen / Settings / Logs · Copied", (m, n) => settingsScreen(n, m, "Logs", c => c.appendChild(inst("Log Table", { State: "Copied" }, { name: "Log Table" }))), null, UI + "LoggerView.swift:231", "2 s after Copy Logs; drawn from code");
scr("Screen / Settings / Logs · Save panel", (m, n) => { const f = settingsScreen(n, m, "Logs", c => c.appendChild(inst("Log Table", { State: "Entries" }, { name: "Log Table" })));
  const s = inst("Overlay / Scrim", {}, { name: "Scrim" }); f.appendChild(s); abs(s, 0, 0); const p = inst("System / Save Panel", {}, { name: "Panel / Save logs" }); f.appendChild(p); abs(p, 100, 140); return f; },
  null, UI + "LoggerView.swift:242", "NSSavePanel; drawn from code");
scr("Screen / Settings / Logs · Empty", (m, n) => settingsScreen(n, m, "Logs", c => c.appendChild(inst("Log Table", { State: "Empty" }, { name: "Log Table" }))), "screen-settings-logs-empty", UI + "LoggerView.swift:140");
scr("Screen / Settings / About", (m, n) => settingsScreen(n, m, "About", c => {
  const top = F("Identity", { dir: "V", gap: "md", align: "CENTER" }, [inst("About / App Icon"), T("Lively", "title"), T("Version 1.2.0 (120)", "mono", "mutedForeground", { name: "Version" })]);
  c.appendChild(top); grow(top);
  const links = F("Links", { dir: "V", r: "lg", fill: ["card", 0.92], stroke: ["border", 0.35] });
  [["View on GitHub", "chevron.left.forwardslash.chevron.right"], ["Report an Issue", "exclamationmark.bubble"], ["Privacy Policy", "hand.raised"]].forEach(([t], i) => {
    if (i) links.appendChild(inst("Divider", { Width: "Card" })); links.appendChild(inst("About / Link Row", {}, { name: `Link / ${t}`, text: { Title: t } })); });
  c.appendChild(links); c.appendChild(inst("About / First Launch Help"));
}), "screen-settings-about", UI + "AboutView.swift:13", "link icons share one drawing in this file (see Components)");
scr("Screen / Library / Empty", (m, n) => libraryScreen(n, m, {}), "screen-library-empty", UI + "LibraryView.swift:126");
scr("Screen / Library / Add panel", (m, n) => libraryScreen(n, m, { overlay: [overlayPanel("Add to library")] }), null, UI + "LibraryView.swift:195", "NSOpenPanel; drawn from code");
scr("Screen / Library / Add error", (m, n) => libraryScreen(n, m, { error: true }), null, UI + "LibraryView.swift:27", "drawn from code");
scr("Screen / Library / Grid", (m, n) => libraryScreen(n, m, { multi: true, items: LIB_ITEMS_MULTI }), "screen-library-grid", UI + "LibraryView.swift:165");
scr("Screen / Library / Grid · One display", (m, n) => libraryScreen(n, m, { items: LIB_ITEMS_ONE }), "screen-library-grid-single-display", UI + "LibraryView.swift:181");
scr("Screen / Library / Remove from library", (m, n) => libraryScreen(n, m, { multi: true, items: LIB_ITEMS_MULTI, overlay: [libDialog("Remove from library")] }), null, UI + "LibraryView.swift:424", "drawn from code");
scr("Screen / Library / Apply to all", (m, n) => libraryScreen(n, m, { multi: true, items: LIB_ITEMS_MULTI, overlay: [libDialog("Apply to all displays")] }), null, UI + "LibraryView.swift:436", "drawn from code");
scr("Screen / Desktop / Wallpaper playing", (m, n) => desktopScreen(n, m), null, "Sources/Lively/Core/WallpaperWindow.swift", "the product itself: video behind the desktop; fixture clip frame");

{
  const t = T("Screens", "title", "foreground", { name: "Title", size: 32, literal: "#1D1D1F" }); t.x = 48; t.y = 48; screensPage.appendChild(t);
  const s = T("Every screen, light then dark, rebuilt from component instances. Beside each frame is the offscreen render of the real SwiftUI view " +
    "(design/renders, from Tests/LivelyTests/RenderHarness) where the state can be reached with fixtures; frames without one are drawn from code and say why.",
    "body", "mutedForeground", { name: "Subtitle", size: 14, w: 1800, literal: "#6E6E73" });
  s.x = 48; s.y = 100; screensPage.appendChild(s);
}
let sy = 180;
for (const spec of S) {
  const x0 = 48;
  const label = T(spec.name, "title", "foreground", { size: 18, name: `Label / ${spec.name}`, literal: "#1D1D1F" }); label.x = x0; label.y = sy; screensPage.appendChild(label);
  const meta = T(`source ${spec.source}${spec.note ? "  ·  " + spec.note : ""}${spec.render ? "  ·  render design/renders/" + spec.render + ".{light,dark}.png" : "  ·  no render"}`,
    "footnote", "mutedForeground", { size: 12, name: `Source / ${spec.name}`, literal: "#6E6E73" });
  meta.x = x0; meta.y = sy + 26; screensPage.appendChild(meta);
  let x = x0, rowH = 0;
  for (const mode of ["light", "dark"]) {
    const name = mode === "light" ? spec.name : `${spec.name} (Dark)`;
    let f = spec.build(mode, name);
    screensPage.appendChild(f);
    settle(f);
    applyMode(f, mode);
    if (mode === "light") { f = figma.createComponentFromNode(f); SCREEN[spec.name] = f; }
    f.x = x; f.y = sy + 52; f.description = `source ${spec.source}`;
    MAP.screens.push({ name, id: f.id, mode, source: spec.source, render: spec.render ? `design/renders/${spec.render}.${mode}.png` : null });
    x += f.width + 24; rowH = Math.max(rowH, f.height);
    if (spec.render) {
      const key = `render:${spec.render}.${mode}`;
      const meta2 = DATA.renderSize[spec.render];
      if (meta2 && DATA.images[key]) {
        const r = imageRect(`Render / ${spec.render}.${mode}`, key, meta2.w, meta2.h, 0, "FIT");
        setP(r, "strokes", [paint("border")]); r.strokeWeight = 1;
        screensPage.appendChild(r); r.x = x; r.y = sy + 52; x += meta2.w + 56; rowH = Math.max(rowH, meta2.h);
      }
    } else x += 32;
  }
  sy += 52 + rowH + 64;
}

// ================================================================ FLOWS
const flowsPage = page("Flows");
const FLOWS = DATA.flows;
{
  const t = T("Flows", "title", "foreground", { name: "Title", size: 32, literal: "#1D1D1F" }); t.x = 48; t.y = 48; flowsPage.appendChild(t);
  const s = T("One row per user flow: instances of the Screens page frames (light), left to right, joined by connectors labelled with the user's action. " +
    "The same journeys are clickable in design/prototype (flows.json).", "body", "mutedForeground", { name: "Subtitle", size: 14, w: 1600, literal: "#6E6E73" });
  s.x = 48; s.y = 100; flowsPage.appendChild(s);
}
const LINKS = {}; for (const l of DATA.links) LINKS[`${l.from}→${l.to}`] = l;
let fy = 180;
const SCALE = 0.42;
for (const flow of FLOWS) {
  const row = F(`Flow / ${flow.name}`, {}); row.fills = []; flowsPage.appendChild(row); row.x = 48; row.y = fy;
  const title = T(flow.name, "title", "foreground", { size: 18, name: "Flow name", literal: "#1D1D1F" }); row.appendChild(title); title.x = 0; title.y = 0;
  if (flow.note) { const n = T(flow.note, "footnote", "mutedForeground", { size: 12, name: "Flow note", w: 1600, literal: "#6E6E73" }); row.appendChild(n); n.x = 0; n.y = 26; }
  let x = 0, h = 0; const nodes = [];
  for (const sname of flow.screens) {
    const comp = SCREEN[sname];
    const i = instanceOf(comp); i.name = sname; i.rescale(SCALE);
    row.appendChild(i); i.x = x; i.y = 56; nodes.push(i);
    x += i.width + 150; h = Math.max(h, i.height);
  }
  row.resize(Math.max(400, x), 56 + h + 20);
  row.clipsContent = false;
  for (let k = 0; k + 1 < nodes.length; k++) {
    const a = nodes[k], b = nodes[k + 1];
    const link = LINKS[`${flow.screens[k]}→${flow.screens[k + 1]}`];
    const cn = figma.createConnector(); flowsPage.appendChild(cn);
    cn.name = `Connector / ${link ? link.label : "next"}`;
    try { cn.connectorStart = { endpointNodeId: a.id, magnet: "RIGHT" }; cn.connectorEnd = { endpointNodeId: b.id, magnet: "LEFT" }; }
    catch (e) { cn.remove(); }
    setP(cn, "strokes", [paint("primary")]); cn.strokeWeight = 2; cn.connectorEndStrokeCap = "ARROW_LINES";
    const lab = T(link ? link.label : "", "caption", "primary", { size: 12, weight: "Semi Bold", name: "Action", w: 136, align: "CENTER", literal: "#007078" });
    row.appendChild(lab); lab.x = a.x + a.width + 7; lab.y = 56 + h / 2 - 30;
  }
  fy += 56 + h + 90;
}

// ================================================================ wrap up
const order = ["Tokens", "Motion", "Components", "States", "Screens", "Flows"];
for (const [i, n] of order.entries()) { const p = figma.root.children.find(q => q.name === n); if (p) figma.root.insertChild(i, p); }
return { pages: figma.root.children.map(p => p.name), componentSets: Object.keys(SETS).length,
  variants: Object.values(SETS).reduce((a, s) => a + s.list.length, 0), screens: S.length, screenFrames: MAP.screens.length, flows: FLOWS.length,
  missing: MISSING, map: MAP };
