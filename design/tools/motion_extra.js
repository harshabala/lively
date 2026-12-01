// Adds the view-level animations (design/motion-extra.json) to the Motion page built by build_fig.py.
const ROWS = __DATA__;
await figma.loadFontAsync({ family: "Inter", style: "Regular" });
await figma.loadFontAsync({ family: "Inter", style: "Semi Bold" });
const page = figma.root.children.find(p => p.name === "Motion");
const board = page.children.find(n => n.name.endsWith("— Motion"));
const vars = figma.variables.getLocalVariables();
const V = n => vars.find(v => v.name === `LivelyBrand/${n}`);
const paint = (n, o = 1) => figma.variables.setBoundVariableForPaint({ type: "SOLID", color: { r: 0, g: 0, b: 0 }, opacity: o }, "color", V(n));
function text(s, size, style, color, w) {
  const t = figma.createText(); t.fontName = { family: "Inter", style }; t.characters = s; t.fontSize = size; t.fills = [paint(color)];
  if (w) { t.textAutoResize = "HEIGHT"; t.resize(w, t.height); } return t;
}
for (const old of board.children.filter(n => n.name.startsWith("View animations"))) old.remove();
let y = board.height - 40;
const sec = figma.createFrame(); sec.name = `View animations (${ROWS.length})`; sec.fills = []; sec.x = 48; sec.y = y; board.appendChild(sec);
sec.layoutMode = "VERTICAL"; sec.itemSpacing = 12; sec.primaryAxisSizingMode = "AUTO"; sec.counterAxisSizingMode = "AUTO";
const h = text(`View animations (${ROWS.length}): what the views animate, and what Reduce Motion does instead`, 20, "Semi Bold", "foreground"); h.name = "Section / View animations"; sec.appendChild(h);
const grid = figma.createFrame(); grid.name = "Cards"; grid.fills = []; grid.layoutMode = "HORIZONTAL"; grid.layoutWrap = "WRAP";
grid.itemSpacing = 16; grid.counterAxisSpacing = 16; grid.primaryAxisSizingMode = "FIXED"; grid.counterAxisSizingMode = "AUTO"; grid.resize(1504, 100);
sec.appendChild(grid);
for (const r of ROWS) {
  const c = figma.createFrame(); c.name = `Animation / ${r.name}`; c.layoutMode = "VERTICAL"; c.itemSpacing = 6;
  for (const k of ["paddingTop", "paddingRight", "paddingBottom", "paddingLeft"]) c[k] = 14;
  c.primaryAxisSizingMode = "AUTO"; c.counterAxisSizingMode = "FIXED"; c.resize(364, 100);
  c.fills = [paint("card")]; c.strokes = [paint("border")]; c.strokeWeight = 1; c.cornerRadius = 10;
  c.appendChild(text(r.name, 14, "Semi Bold", "foreground", 336));
  c.appendChild(text(`When: ${r.trigger}`, 11, "Regular", "mutedForeground", 336));
  c.appendChild(text(r.spec, 12, "Regular", "foreground", 336));
  c.appendChild(text(`Reduce Motion: ${r.reduceMotion}`, 11, "Regular", "primary", 336));
  c.appendChild(text(r.source, 10, "Regular", "mutedForeground", 336));
  grid.appendChild(c);
}
board.resize(board.width, y + sec.height + 60);
return { added: ROWS.length };
