---
name: "Lively 2.0"
description: "macOS-native live wallpaper utility design system featuring disciplined SF-inspired typographic weights, 8px spatial grid, layered Mist Teal surfaces, and refined menu-bar-to-desktop continuity."
---

> Native app note: implement this in SwiftUI through `LivelyBrand` (already mapped to these hex values). Use SF Pro and SF Mono, not Instrument Sans or Source Code Pro. Use SF Symbols, not Phosphor. Do not draw a fake macOS menu bar or traffic lights; the system provides those. HTML under `DesignReference/` is the screen spec.

## Overview

Lively 2.0 is a calm, precision-crafted macOS utility for managing live video wallpapers across displays, Spaces, and appearance modes. The interface bridges two distinct contexts: a compact **Menu Bar Quick Switcher** for instant status and wallpaper swaps, and an expanded **Full-Size Desktop Workspace** for library curation, display assignment, onboarding, and system settings. Both **Light Mode** and **Dark Mode** are first-class supported appearances (`darkMode: 'class'`).

The visual language draws from **macOS HIG / Corporate Modern** with restrained **Tonal Layers** and crisp hairline separation. Hierarchy is driven by deliberate font weights (400, 500, 600, 700), an 8px spatial grid, **Phosphor Icons** (`@phosphor-icons/web@2.1.1`), and disciplined negative space rather than heavy shadows or glowing borders.

## Colors

The **Minimal Mist** palette supports both **Light Mode** (`#F7F8F8` canvas, `#FFFFFF` elevated cards, `#F1F3F3` sidebar, `#00685F` deep ocean-teal primary) and **Dark Mode** (`#0F1413` obsidian-slate canvas, `#171D1C` / `#1B2120` tonal cards, `#1E7A70` refined deep-teal primary with `#FFFFFF` label). In both modes, the primary accent is reserved strictly for meaningful moments: the single primary CTA per view, active toggle switches, and live playback status dots (under 5% of surface area). Navigation pills, inactive action buttons, icons, and card selections rely on crisp neutral tonal stepping and hairline borders rather than colored fills. Semantic status colors (`error`, `tertiary` warning) appear only for genuine destructive or system states (such as Battery Saver / Low Power Mode).

```yaml
colors:
  light:
    primary: "#00685F"
    on-primary: "#FFFFFF"
    primary-container: "#00544D"
    on-primary-container: "#F4FFFC"
    secondary: "#535C5B"
    on-secondary: "#FFFFFF"
    secondary-container: "#E4E9E8"
    on-secondary-container: "#181B1B"
    tertiary: "#924628"
    on-tertiary: "#FFFFFF"
    tertiary-container: "#B05E3D"
    on-tertiary-container: "#FFFBFF"
    error: "#BA1A1A"
    on-error: "#FFFFFF"
    error-container: "#FFDAD6"
    on-error-container: "#93000A"
    background: "#F7F8F8"
    on-background: "#181B1B"
    surface: "#F7F8F8"
    surface-dim: "#D8DCDC"
    surface-bright: "#FFFFFF"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#F1F3F3"
    surface-container: "#EAECEC"
    surface-container-high: "#E3E6E6"
    surface-container-highest: "#DCE0E0"
    on-surface: "#181B1B"
    surface-variant: "#E4E9E8"
    on-surface-variant: "#535C5B"
    outline: "#727A79"
    outline-variant: "#D0D5D5"
    inverse-surface: "#2C3130"
    inverse-on-surface: "#F1F3F3"
    inverse-primary: "#6BD8CB"
  dark:
    primary: "#1E7A70"
    on-primary: "#FFFFFF"
    primary-container: "#278E82"
    on-primary-container: "#FFFFFF"
    secondary: "#A6CFC8"
    on-secondary: "#0E3632"
    secondary-container: "#274D48"
    on-secondary-container: "#95BDB6"
    tertiary: "#FFB59A"
    on-tertiary: "#591C02"
    tertiary-container: "#D27956"
    on-tertiary-container: "#390E00"
    error: "#FFB4AB"
    on-error: "#690005"
    error-container: "#93000A"
    on-error-container: "#FFDAD6"
    background: "#0F1413"
    on-background: "#DEE4E1"
    surface: "#0F1413"
    surface-dim: "#0F1413"
    surface-bright: "#353A39"
    surface-container-lowest: "#0A0F0E"
    surface-container-low: "#171D1C"
    surface-container: "#1B2120"
    surface-container-high: "#262B2A"
    surface-container-highest: "#303635"
    on-surface: "#DEE4E1"
    surface-variant: "#3D4947"
    on-surface-variant: "#BCC9C6"
    outline: "#879391"
    outline-variant: "#3D4947"
    inverse-surface: "#DEE4E1"
    inverse-on-surface: "#2C3130"
    inverse-primary: "#006A61"
```

## Typography

A single-family **Instrument Sans** hierarchy (chosen as a crisp web-hosted counterpart to macOS SF Pro) establishes clear visual order through deliberate weight steps (`700` for display/hero, `600` for window and section headings, `500` for interactive controls, menus, and active selections, `400` for body copy and descriptions). **Source Code Pro** is used strictly for filenames, resolutions, frame rates, version numbers, and diagnostic logs, with `tabular-nums` applied to all numeric metadata.

```yaml
typography:
  display-lg:
    fontFamily: "Instrument Sans"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 42px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Instrument Sans"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Instrument Sans"
    fontSize: 24px
    fontWeight: 600
    lineHeight: 30px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Instrument Sans"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: -0.15px
  title-md:
    fontFamily: "Instrument Sans"
    fontSize: 15px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  body-md:
    fontFamily: "Instrument Sans"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0px
  label-lg:
    fontFamily: "Instrument Sans"
    fontSize: 13px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0px
  label-md:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 14px
    letterSpacing: 0.2px
  mono-sm:
    fontFamily: "Source Code Pro"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0px
```

## Layout & Spacing

Every surface adheres to a strict **8px spatial grid** with a 4px micro-step for tight icon-to-label pairing.
- **Menu Bar Popover (`400px`):** Fixed `w-[400px]` right-anchored popover beneath a `32px` (`h-[32px]`) simulated macOS menu bar, `16px` (`p-lg`) outer padding, `12px` (`gap-md`) vertical rhythm between the status header (`w-7 h-7` twinkling-star app mark + `32px` icon action buttons), `aspect-video` active display preview, `2×2` Quick Switch wallpaper grid, and footer expand bar.
- **Full-Size Desktop Window (`1060px`):** `max-w-[1060px]` unified macOS window chrome with a `52px` (`h-[52px]`) top bar: 3 traffic-light dots + `w-7 h-7` borderless transparent squircle mark + `Lively` title on the left; centered `Displays | Library | Settings` `rounded-full` segmented pill bar (`ph-desktop`, `ph-images`, `ph-gear`) using declarative `<a href="...">` links; and right-side uniform `32px` (`w-8 h-8 rounded-sm`) icon actions + `h-8` `+ Add Video` primary CTA.
- **Onboarding Wizard (`600px`):** Centered `max-w-[600px]` modal sheet with `52px` (`h-[52px]`) header, explicit step indicator, Starship Catch live video preview with twinkling stars, and `h-8` primary/secondary action footer.
- **Strict Control Sizing:** All primary/secondary text buttons are `h-8` (`32px`) and all icon-only buttons are `w-8 h-8` (`32px`) in both Light Mode and Dark Mode. Never use `h-7` or `h-9` on action buttons.

```yaml
spacing:
  xs: 4px
  sm: 8px
  md: 12px
  lg: 16px
  xl: 24px
  2xl: 32px
  3xl: 48px
```

## App Icon & Media Assets

- **macOS Dock / Bundle Icon (`.icns`):** `images/lively_icon_light_mechazilla.jpg` (Light Mode) and `images/lively_icon_dark_mechazilla.jpg` (Dark Mode). Features Mechazilla catching Starship with a Play badge indicator of identical dimensions across both appearances.
- **In-App Header & Menu Bar Mark:** `images/lively_icon_light_mark.png` (Light Mode) and `images/lively_icon_dark_mark.png` (Dark Mode) — `512×512` transparent-corner squircles rendered borderless at `w-7 h-7 shrink-0 object-contain` with no outer background box.
- **Twinkling Stars Overlay:** Menu Bar popovers and Onboarding Step 1 pair the app icon mark and Starship Catch live preview with subtle CSS `@keyframes twinkle` star dots (`.star-dot-xs` and 4px-grid-aligned dots).
- **Bundled Wallpapers (`/workspace/images/`):** `wallpaper_starship_catch.jpg`, `wallpaper_ocean_drift.jpg`, `wallpaper_aurora_borealis.jpg`, `wallpaper_city_rain.jpg`, `wallpaper_dune_sunset.jpg`, `wallpaper_forest_mist.jpg`, `wallpaper_alpine_dawn.jpg`.

## Elevation & Depth

Depth is communicated through **tonal surface stepping** (`surface` → `surface-container-low` → `surface-container-lowest`) paired with subtle `1px` `outline-variant` hairlines. Avoid heavy drop shadows on inner cards; reserve soft ambient elevation exclusively for floating overlays (Menu Bar Popover, Onboarding Modal, Context Menus). Never stack glassmorphism inside cards or drop zones.

## Shapes

Corner radii follow **concentric nesting** (`inner radius = outer radius − padding`) so nested thumbnails, segmented pills, and buttons sit naturally inside cards and popovers. Action buttons use `rounded-sm` (`6px`); segmented navigation pills and live status dots use `rounded-full`.

```yaml
rounded:
  xs: 4px
  sm: 6px
  md: 8px
  lg: 12px
  xl: 16px
  full: 9999px
```

## Motion & Micro-interaction

Motion is crisp, immediate, and macOS-native. Interactive hover, button press (`active:scale-[0.98]`), switch, and selection states resolve in `180ms cubic-bezier(0.2, 0.8, 0.2, 1)`, while popover expansion, overlay fade, and onboarding step transitions use a `220ms` decelerating curve.
- **Live Wallpaper Preview (`liveSlowPan`):** Subtle continuous slow pan/scale on active `aspect-video` previews when playback is active.
- **Twinkling Stars (`twinkle`):** Gentle opacity/scale pulse on star dots in the app icon mark and Starship Catch preview.
- **Battery Saver Pulse (`batteryCellBlink`):** `1.5s` gentle pulse on the yellow battery cell SVG when Low Power Mode pauses playback.
- Respect `prefers-reduced-motion: reduce` by disabling non-essential transforms and loops.

```yaml
motion:
  state-change:
    duration: 180ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0.8, 0.2, 1)
  surface-enter:
    duration: 220ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Low Power / Battery Saver Behavior

When battery drops below the user-configured threshold (configured in `SettingsPlayback.html`, e.g., `25%`), Lively automatically pauses live video playback to preserve battery:
- **Status Indicators:** Shows `18%` with a blinking yellow battery cell SVG (`@keyframes batteryCellBlink`) in the macOS menu bar (`text-light-on-surface` for crisp contrast), Menu Bar popover header, and Displays workspace header (`18% · Low Power Mode`).
- **Paused Overlay Card:** Dimmed wallpaper preview displays a single compact Apple-style `Paused to save battery` card:
  - **Displays (`DisplaysBatteryPaused.html`):** Actions `Adjust Limit` (navigates to `SettingsPlayback.html`) and `Resume Anyway` (triggers `resumeFromBatterySaver()`).
  - **Menu Bar (`MenuBarBatteryPaused.html`):** One-line status `Below 25% limit · Resumes on power`, with `Adjust Limit` (navigates to `SettingsPlayback.html`) and `Resume` (triggers `resumeFromBatterySaver()`).

## Voice & Content Strategy

Copy is **calm, concise, and utility-first**.
- **Capitalisation:** Title Case for navigation items, window titles, and primary buttons (`Choose Video`, `Expand App`, `Apply to All Displays`); Sentence case for helper descriptions and status lines.
- **Terminology:** Always say **Wallpaper** (not "background video"), **Display** (not "monitor"), and **Space** (capitalized, matching macOS).
- **Actions:** Use clear verb phrases (`Set on Display 1`, `Pause Playback`, `Reveal in Finder`) and never truncate labels inside buttons or menus.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Dropdown Menu** → `@components/dropdown-menu.html` — `dropdown-menu-standard`, `dropdown-menu-with-icon`, `dropdown-menu-with-submenu`
- **Tabs** → `@components/tabs.html` — `tabs-horizontal`, `tabs-with-icon`
- **Toggle** → `@components/toggle.html` — `toggle-standard`, `toggle-label`, `toggle-description`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`

## Canonical Screen Inventory (22 Screens)

All 22 screens live under `screens/` and link to `../../design-systems/lively-v2/tailwind.config.js`:

### Light Mode (17 Screens)
1. `screens/onboarding-wizard/OnboardingWizard.html` — `1. Onboarding Wizard` (Step 1 Starship Catch live video + twinkling stars)
2. `screens/menu-bar-popover/MenuBarPopover.html` — `2. Menu Bar Quick Switcher`
3. `screens/menu-bar-update/MenuBarUpdateAvailable.html` — `2b. Menu Bar — Update Available`
4. `screens/menu-bar-menus/MenuBarMenusOpen.html` — `2c. Menu Bar — Actions & Scale Menus Open`
5. `screens/menu-bar-battery-paused/MenuBarBatteryPaused.html` — `2e. Menu Bar — Battery Saver Paused`
6. `screens/displays-workspace/DisplaysWorkspace.html` — `3. Displays & Active Wallpapers`
7. `screens/displays-update/DisplaysUpdateAvailable.html` — `3b. Displays — Update Available`
8. `screens/displays-menu/DisplaysMenuOpen.html` — `3c. Displays — Actions Menu Open`
9. `screens/displays-battery-paused/DisplaysBatteryPaused.html` — `3d. Displays — Battery Saver Paused`
10. `screens/wallpaper-library/WallpaperLibrary.html` — `4. Wallpaper Library`
11. `screens/wallpaper-library-remove/WallpaperLibraryRemove.html` — `4b. Library — Actions & Remove Video`
12. `screens/settings-details/SettingsDetails.html` — `5. Settings & Details` (General)
13. `screens/settings-playback/SettingsPlayback.html` — `5b. Settings — Playback` (includes Battery Saver threshold)
14. `screens/settings-logs-about/SettingsLogsAbout.html` — `5c. Settings — Logs & About`
15. `screens/add-video/AddVideoFlow.html` — `6. Add Video & Import Flow`
16. `screens/add-video-preview/AddVideoPreview.html` — `6b. Add Video — Preview & Mode`
17. `screens/add-video-confirm/AddVideoConfirm.html` — `6c. Add Video — Confirm`

### Dark Mode (5 Screens)
18. `screens/menu-bar-dark/MenuBarDark.html` — `2d. Menu Bar — Dark Mode`
19. `screens/displays-dark/DisplaysDark.html` — `3e. Displays — Dark Mode`
20. `screens/wallpaper-library-dark/WallpaperLibraryDark.html` — `4c. Library — Dark Mode`
21. `screens/settings-dark/SettingsDark.html` — `5d. Settings — Dark Mode`
22. `screens/add-video-dark/AddVideoDark.html` — `6d. Add Video — Dark Mode`
