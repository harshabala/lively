# Lively design system

The complete design of Lively in OpenPencil, generated from the code so the owner can refine it in `lively.fig` and
hand the changes back to a coding agent. Reference example for the Swift products (2026-12-01). Everything here except
`CHANGES.md` is generated; do not edit the JSON or the `.fig` structure by hand, rebuild instead.

## Contents

| Path | What it holds |
|---|---|
| `lively.fig` | Open in OpenPencil. Six pages: **Tokens**, **Motion**, **Components**, **States**, **Screens**, **Flows** (below). |
| `inventory.md` | The completeness checklist: every screen, component (with variants and states), flow and mode, each with `file:line`. |
| `component-map.json` | Every component set (and each variant) and every screen frame → node id → source file; screens also name their render. |
| `flows.json` | Links and journeys for the clickable prototype (`page`, `start`, `links` with exact hotspot names, `flows`). |
| `prototype/` | Clickable HTML prototype built from `lively.fig` + `flows.json` (`prototype/index.html`). |
| `renders/` | Offscreen renders of the real SwiftUI views, light and dark (`<name>.light.png`, `<name>.dark.png`), fixture clip stills and `manifest.json`. |
| `screenshots/` | One PNG per `.fig` page at 0.5×. |
| `tokens.json`, `motion.json` | Tokens and animation tokens from `LivelyBrand.swift`, W3C format, each with `source: file:line`. |
| `motion-extra.json` | The view-level animations the token extractor cannot see (transitions, symbol effects, the drop-zone aurora…), with the Reduce Motion behaviour of each. |
| `fig.json` | Colour roles for the Tokens/Motion pages; `screens`/`states` stay empty (this build draws those pages). |
| `CHANGES.md` | The owner's change list for the coding agent. |
| `tools/` | The build: `render_swift.sh`, `build_full_fig.py` (+ `full_fig.js`, `motion_extra.js`), `build_fig.py`, `extract_swift_tokens.py`, `build_prototype.py`. |

### The pages

- **Tokens**: colour variables ("Lively / Colour", modes `dark (base)` and `light`) and dimension variables ("Lively /
  Dimension": spacing, radius, shadow, and the font size of every `LivelyBrand.Typography` style), with swatches and source lines.
  The build adds `System/*` colours for the system colours the views use directly (see findings).
- **Motion**: the four `LivelyBrand.Motion` springs, reduced-motion call sites, and 22 view animations with what Reduce Motion does instead.
- **Components**: 63 component sets, 196 variants. Names follow the code (`Button / Capsule`, `Screen Card`, `Drop Zone`);
  each set's description names its source. Fills, strokes, radii, paddings, gaps and font sizes are bound to the variables.
  Icons are Lucide drawings named after the SF Symbol the code uses (`Icon / speaker.slash.fill`); type is Inter standing in for SF Pro.
- **States**: one row per component set, every variant as an instance, light box then dark box.
- **Screens**: 50 screens × light and dark = 100 frames (`Screen / Displays / Assigned`, `… (Dark)`), built from
  instances. The light frame of each is a component so the Flows page can instance it. Beside each frame is the render
  of the real view (29 screens) or a note saying why it is drawn from code (21: system panels and alerts, private view state, machine state).
- **Flows**: 23 rows of screen instances joined by connectors labelled with the user's action.

## Coverage

| | Inventory | In `lively.fig` | Coverage |
|---|---|---|---|
| Screens | 50 | 50 screens, 100 frames (light + dark) | 100 % |
| Screens with a render of the real view | 50 | 29 | 58 % (gaps below) |
| Components | 63 sets | 63 component sets | 100 % |
| States (variants) | 196 | 196 variants, each an instance on States in both modes | 100 % |
| Flows | 23 | 23 rows on Flows, 23 journeys in `flows.json` | 100 % |
| Modes | 8 | 7 (light/dark appearance, Light & Dark wallpaper, Reduce Motion, multiple displays, Spaces, keyboard focus, window sizes) | 7 of 8 |

Gaps, one line each:
- 21 screens have no render: their state is private `@State` in the view (drop targeting, validating, error toast,
  Playing banner, Copied), comes from the machine (thermal, battery, a GitHub update), or is AppKit system UI (NSAlert,
  confirmation dialogs, NSOpenPanel, NSSavePanel, status item, the wallpaper window). They are drawn from the code.
- Settings renders show `PreferencesView` without the popover's top chrome: the selected tab is private state.
- High contrast: the code does nothing beyond system colours, so there is nothing to draw.
- Icons and type are stand-ins (Lucide for SF Symbols, Inter for SF Pro); the renders show the real ones.

## Regenerate

    design/tools/render_swift.sh                     # renders of the real views (~2 min), see below
    python3 -I design/tools/build_full_fig.py .      # tokens → lively.fig (all six pages) → component-map.json (~3 min)
    python3 -I design/tools/build_prototype.py .     # prototype/ from lively.fig + flows.json
    for p in Tokens Motion Components States Screens Flows; do
      openpencil export design/lively.fig -f png --page $p -s 0.5 -o design/screenshots/$(echo $p | tr A-Z a-z).png; done
    openpencil lint design/lively.fig --preset strict

`build_full_fig.py` runs `extract_swift_tokens.py` and `build_fig.py` first (Tokens and Motion pages, variables), then
`motion_extra.js` (view animations) and `full_fig.js` (Components, States, Screens, Flows). To change a screen or
component after a code change, edit its builder in `full_fig.js` (screens are listed in the `scr(...)` table, flows in
`flows.json`) and rebuild.

### Render harness (test target only)

`Tests/LivelyTests/RenderHarness/` renders the real SwiftUI views offscreen. **Product code and `Package.swift` are
unchanged**; the harness is two files in the existing `LivelyTests` target and is a no-op unless `LIVELY_RENDER_DIR` is set.

- Each view is hosted in an `NSHostingView` inside a borderless `NSWindow` that is never ordered on screen, with the
  window's appearance set to `aqua` / `darkAqua`, and drawn with `cacheDisplay(in:to:)` at 2×. `ImageRenderer` is not
  used: it cannot draw AppKit-backed controls (Toggle, Picker, Slider) or `NSVisualEffectView`.
- Fixtures: fake `NSScreen`s ("Built-in Display", "Studio Display", "Side Monitor") swapped in for `NSScreen.screens` and
  `desktopImageURL(for:)` only while a `SpaceMonitor` refreshes; five generated H.264 gradient clips (AVAssetWriter);
  temporary `ConfigStore` / `WallpaperLibraryManager` directories; fixture log lines; `AppPreferences` isolated by the
  product's own `LIVELY_PERF_MODE` defaults suite (purged afterwards); `Bundle.main.infoDictionary` returns the app's
  `Info.plist` so About shows the real version; `WallpaperController` gets its own empty store, so no wallpaper window opens.
- Root animations are disabled so each snapshot is the settled state. The "Detecting" state is caught by posting
  `activeSpaceDidChangeNotification` and snapshotting synchronously.
- It never launches the app, never shows a window and never touches screen recording, files outside temp, or the network.
- On Command Line Tools only, `swift test` needs the swift-testing macro plugin path; `render_swift.sh` adds it.

## Lint

`openpencil lint design/lively.fig --preset strict` at build time: **14 errors, 5,201 warnings, 0 info**.

- **Errors (14), all `color-contrast`, none from the drawing.** They are the product's own colour pairs, listed as
  findings below: `systemRed` text on its 10 % tint (Reset…, 4.41:1), white on the 92 % `systemRed` toast (3.86:1),
  white display-name badge on `overlayBackground` over an empty display (3.59:1), `systemRed` error text on the light
  window background (3.00:1), and AppKit's own alert/panel buttons (white on `controlAccentColor` 3.65:1, red
  destructive alert text 3.87:1), which Lively does not style.
- **Warnings (5,201)** by rule: text-style-required 1,327 (OpenPencil wants text styles; sizes are bound to
  `LivelyBrand/Typography/*/size` variables instead, and page annotations are deliberately unbound), consistent-spacing
  675 and pixel-perfect 656 (macOS layout values from code such as 3, 6 and 10 pt, and scaled flow instances),
  min-text-size 598 (macOS footnote and caption are 10 pt), no-hardcoded-colors 473 (page annotations, Lucide icon
  defaults inside instances, traffic lights, image fills), touch-target-size 417 (macOS pointer targets of 24-32 pt),
  no-detached-instances 324 and no-mixed-styles 315 (instance text overrides), no-default-names 138, prefer-auto-layout
  132 (Tokens/Motion boards, absolute overlays), consistent-radius 107 (macOS radii 3, 5, 7, 12 used by system chrome
  and the code), effect-style-required 20, no-deeply-nested 19.

## Design findings for the owner

1. **Contrast** (the 14 lint errors above): `Reset…` and other `destructive` text on a 10 % red tint, the white error
   toast on 92 % red, the white display badge on `overlayBackground` and the light-mode launch-at-login error line are
   below WCAG AA. Consider a darker `destructive` text token for tints and `onDestructive` on a solid red.
2. **System colours outside `LivelyBrand`**: `Color(nsColor: .systemOrange)` (5 places), `.textBackgroundColor`
   (`ScreenSetupPreviewView.swift:21`), `Color.black.opacity(0.28)` scrim (`SettingsContainerView.swift:62`), `.white`
   text on video, and raw `Color(nsColor: .controlBackgroundColor)` instead of `LivelyBrand.card` in `LibraryView`,
   `LoggerView` and `PreferencesView`. The .fig carries them as `System/*` variables so they can be themed, but the
   code cannot follow until they become tokens (a `warning` token would cover the orange).
3. **Literal sizes**: radii 3, 16 and 10 (`DisplaysView`, `AboutView`, `WelcomeSheet`), the 28 pt dismiss button, 148
   and 72 pt log columns, 152 pt sidebar, paddings 7, 12, 14 and 36 in `LoggerView`/`AboutView` are not
   `LivelyBrand.Spacing`/`Radius` tokens.
4. **Logs empty state is unreachable in practice**: ConfigStore logs at launch, so "No activity yet" never shows (the
   render harness clears the log and still gets one entry).
5. **Screen Setup map** (offscreen render): with a portrait display to the left, an assigned display's thumbnail draws
   outside its card and overlaps the neighbour (`ScreenSetupPreviewView.swift:150-177`; the image's
   `aspectRatio(.fill)` is not clipped by the card in the render). Worth checking in the running app.
6. **`LoggerView(embeddedInSettings: false)`** (compact logs) is not used by any screen; it is in Components only.
7. **The Settings tab cannot be deep-linked** (selected tab and section are private `@ViewState`), which is also why
   the Settings renders show the pane without the popover chrome.
8. **Copyright line** in About contains the owner's name (product copy, kept as is).

## The loop

1. Open `lively.fig`. Change colours and sizes in the Variables panel (collections "Lively / Colour" and "Lively /
   Dimension"); components, states, screens and flows follow. Propose layout changes on the Components or Screens page.
2. Record each change in `CHANGES.md`: the token or component name, old and new value, and the source line (component
   descriptions and `component-map.json` give it).
3. Ask the coding agent: "Apply design/CHANGES.md in Lively." It edits the source lines, regenerates the tokens, re-runs
   the render harness and this build, and compares before and after renders.
