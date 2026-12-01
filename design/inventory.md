# Lively UI inventory

Built from the code on branch `design/full` (2026-12-01). Every row names its source `file:line` (paths under
`Sources/Lively/UI/` unless shown) and the node that draws it in `design/lively.fig`. "Render" names the offscreen
render of the real SwiftUI view in `design/renders/` (light and dark); "from code" means the state is private view
state or system state the render harness cannot reach, so the frame is drawn from the code.

Lively has no `Window` scene and no `MenuBarExtra`: it is an `NSApplication` accessory app with an `NSStatusItem` that
toggles an `NSPopover` hosting `SettingsContainerView` (620 × 580), plus one `NSWindow` for the Wallpaper Library
(800 × 600) and one borderless `WallpaperWindow` per display that plays the video.

## 1. Surfaces and screens

### Menu bar and desktop

| # | Screen | Source | .fig frame | Render |
|---|---|---|---|---|
| 1 | Status item (`play.tv.fill`, tooltip "Lively — video wallpapers") | `Sources/LivelyApp/main.swift:64-77` | Screen / Menu bar / Status item | from code (AppKit) |
| 2 | Status item with popover open (transient `NSPopover`, below the item) | `Sources/LivelyApp/main.swift:83-87, 113-127` | Screen / Menu bar / Popover open | from code |
| 3 | Wallpaper window: the video behind desktop icons, one per display | `Sources/Lively/Core/WallpaperWindow.swift`, `Core/WallpaperController.swift:67` | Screen / Desktop / Wallpaper playing | from code (fixture clip still) |

### Popover, Displays tab (`SettingsContainerView` + `DisplaysView` + `ScreenCardView`)

| # | Screen / state | Source | .fig frame | Render |
|---|---|---|---|---|
| 4 | Welcome sheet over a 28 % scrim (first run) | `SettingsContainerView.swift:61-80`, `WelcomeSheet.swift:5` | Screen / Popover / Welcome | screen-popover-welcome |
| 5 | First-run tip strip | `DisplaysView.swift:21, 41-77` | Screen / Displays / First run tip | screen-displays-first-run-tip |
| 6 | One display, no wallpaper | `DisplaysView.swift:79-112`, `ScreenCardView.swift:851` | Screen / Displays / Empty | screen-displays-empty |
| 7 | File picker "Choose a video wallpaper" (NSOpenPanel, prompt Select) | `ScreenCardView.swift:663-682` | Screen / Displays / Choose a video | from code (system panel) |
| 8 | Drag over a drop zone (targeted) | `ScreenCardView.swift:724-730, 858-938` | Screen / Displays / Drop target | from code (drag state) |
| 9 | Validating the dropped/picked video | `ScreenCardView.swift:633-645, 708, 763` | Screen / Displays / Validating | from code |
| 10 | Invalid video: error toast, auto-hides after 5 s | `ScreenCardView.swift:165-178, 614-626` | Screen / Displays / Invalid video | from code |
| 11 | Just assigned: Playing banner + Spaces tip | `ScreenCardView.swift:135-147, 282-355, 559-578` | Screen / Displays / Playing | from code |
| 12 | Assigned (muted) with display settings row and metrics footer | `ScreenCardView.swift:61-217, 419-511`, `DisplaysView.swift:243` | Screen / Displays / Assigned | screen-displays-assigned |
| 13 | Assigned with sound on (volume slider) | `ScreenCardView.swift:454-505` | Screen / Displays / Assigned · Sound on | screen-displays-assigned-sound |
| 14 | Another Space (same view, new space key, empty card) | `Logic/SpaceMonitor.swift:22, 94` | Screen / Displays / Another Space | screen-displays-empty |
| 15 | Two displays | `DisplaysView.swift:89-104` | Screen / Displays / Multiple displays | screen-displays-multi |
| 16 | Playing on one of 2+ displays: Apply to All | `ScreenCardView.swift:297-304` | Screen / Displays / Playing on 2 displays | from code |
| 17 | Apply to all displays? (confirmation dialog) | `ScreenCardView.swift:207-216` | Screen / Displays / Apply to all | from code (system dialog) |
| 18 | All displays assigned | `ScreenCardView.swift:605-612` | Screen / Displays / All displays assigned | from code |
| 19 | Light & Dark mode, one video | `ScreenCardView.swift:81-130` | Screen / Displays / Light & Dark · One video | screen-displays-light-dark-half |
| 20 | Light & Dark mode, both videos | `ScreenCardView.swift:114-130` | Screen / Displays / Light & Dark | screen-displays-light-dark |
| 21 | File missing (banner + placeholder) | `ScreenCardView.swift:221-280, 831-848` | Screen / Displays / File missing | screen-displays-missing-file |
| 22 | Remove wallpaper? (NSAlert, warning) | `ScreenCardView.swift:648-660` | Screen / Displays / Remove wallpaper | from code (system alert) |
| 23 | Paused banner, Resume capsule | `SettingsContainerView.swift:108-117, 263-268` | Screen / Displays / Paused | screen-displays-paused |
| 24 | Update available banner | `SettingsContainerView.swift:220, 281-303` | Screen / Displays / Update available | from code (needs GitHub) |
| 25 | Mac running hot banner | `SettingsContainerView.swift:223, 249-254` | Screen / Displays / Mac running hot | from code (thermal state) |
| 26 | Battery pause banner (threshold) | `SettingsContainerView.swift:225, 255-262, 272-279` | Screen / Displays / Battery pause | from code (battery state) |
| 27 | Forced battery pause (25 % floor), stacked under the update banner | `SettingsContainerView.swift:257-262, 274-276` | Screen / Displays / Battery forced pause | from code |
| 28 | Detecting displays (breathing dots) | `DisplaysView.swift:82-84, 139-162` | Screen / Displays / Detecting | screen-displays-detecting |
| 29 | No displays detected | `DisplaysView.swift:85-87, 114-137` | Screen / Displays / No displays | screen-displays-no-displays |

### Popover, Settings tab (`PreferencesView`)

| # | Screen / state | Source | .fig frame | Render |
|---|---|---|---|---|
| 30 | General | `PreferencesView.swift:201-309` | Screen / Settings / General | screen-settings-general (pane only) |
| 31 | General with Pause on Battery on (threshold slider) | `PreferencesView.swift:224-227, 311-338` | Screen / Settings / General · Pause on Battery | screen-settings-general-battery |
| 32 | General with Check for Updates on | `PreferencesView.swift:241-245` | Screen / Settings / General · Updates on | from code |
| 33 | Launch at login error line | `PreferencesView.swift:248-253, 535-551` | Screen / Settings / General · Launch at login error | from code (SMAppService) |
| 34 | Config error banner ("Could not save settings…") | `PreferencesView.swift:86-91, 152-157, 554-565` | Screen / Settings / General · Save error | from code |
| 35 | Reset Data? alert | `PreferencesView.swift:293-304` | Screen / Settings / Reset Data | from code (system alert) |
| 36 | Playback | `PreferencesView.swift:342-384` | Screen / Settings / Playback | screen-settings-playback |
| 37 | Screen Setup: display map | `PreferencesView.swift:388-403`, `ScreenSetupPreviewView.swift:11-97` | Screen / Settings / Screen Setup | screen-settings-screen-setup |
| 38 | Screen Setup: no displays | `ScreenSetupPreviewView.swift:53-71` | Screen / Settings / Screen Setup · No displays | screen-settings-screen-setup-empty |
| 39 | Logs with entries | `PreferencesView.swift:407-415`, `LoggerView.swift:28-138` | Screen / Settings / Logs | screen-settings-logs |
| 40 | Logs after Copy Logs ("Copied", 2 s) | `LoggerView.swift:81-86, 231-240` | Screen / Settings / Logs · Copied | from code |
| 41 | Save logs panel (NSSavePanel) | `LoggerView.swift:242-256` | Screen / Settings / Logs · Save panel | from code (system panel) |
| 42 | Logs empty | `LoggerView.swift:50-51, 140-157` | Screen / Settings / Logs · Empty | screen-settings-logs-empty |
| 43 | About | `PreferencesView.swift:419-429`, `AboutView.swift:13-147` | Screen / Settings / About | screen-settings-about |

### Wallpaper Library window (`LibraryWindowController` + `LibraryView`)

| # | Screen / state | Source | .fig frame | Render |
|---|---|---|---|---|
| 44 | Empty library | `LibraryWindowPresenter.swift:11-33`, `LibraryView.swift:126-161` | Screen / Library / Empty | screen-library-empty |
| 45 | Add panel (NSOpenPanel, multiple, prompt Add) | `LibraryView.swift:195-232` | Screen / Library / Add panel | from code (system panel) |
| 46 | Add error banner | `LibraryView.swift:27-29, 257-285` | Screen / Library / Add error | from code |
| 47 | Grid, 2+ displays (target picker, All displays, a missing file) | `LibraryView.swift:70-97, 165-191, 290-449` | Screen / Library / Grid | screen-library-grid |
| 48 | Grid, one display | `LibraryView.swift:70, 181` | Screen / Library / Grid · One display | screen-library-grid-single-display |
| 49 | Remove from library? (confirmation dialog) | `LibraryView.swift:424-435` | Screen / Library / Remove from library | from code (system dialog) |
| 50 | Apply to every connected display? (confirmation dialog) | `LibraryView.swift:436-447` | Screen / Library / Apply to all | from code (system dialog) |

## 2. Components

Every row is a component set on the Components page; every variant listed is a variant of that set and an instance on
the States page.

| # | Component set | Variants × states (as in code) | Source |
|---|---|---|---|
| 1 | Focus Ring | Unfocused, Focused (2 pt primary 55 %) | `FocusChrome.swift:5-28` |
| 2 | Button / Primary | Content Text / Plus / Download × Default, Pressed, Focused, Disabled (12) | `WelcomeSheet.swift:52`, `LibraryView.swift:99, 140`, `LoggerView.swift:104` |
| 3 | Button / Primary Wide | Default, Pressed, Focused | `ScreenSetupPreviewView.swift:28` |
| 4 | Button / Tinted | Default, Pressed, Focused | `DisplaysView.swift:164` |
| 5 | Button / Destructive Tinted | Default, Pressed, Focused | `PreferencesView.swift:269` |
| 6 | Button / Outline | Default, Pressed, Copied, Disabled | `LoggerView.swift:77` |
| 7 | Button / Capsule | Pause / Resume / Quit × Default, Pressed, Focused (9) | `SettingsContainerView.swift:176` |
| 8 | Button / Text | Primary / Muted / Destructive × Default, Pressed, Focused (9) | `SettingsContainerView.swift:290`, `ScreenCardView.swift:257, 298, 337`, `LibraryView.swift:366-407`, `WelcomeSheet.swift:39` |
| 9 | Button / Dismiss | Default, Pressed, Focused | `DisplaysView.swift:55`, `ScreenCardView.swift:305`, `LibraryView.swift:265` |
| 10 | Button / Remove Wallpaper | Default, Pressed | `ScreenCardView.swift:396` |
| 11 | Button / Mute | Muted, Unmuted | `ScreenCardView.swift:454` |
| 12 | Button / Clear Video | Default | `ScreenCardView.swift:794` |
| 13 | Button / Library Overlay | Apply / Remove × Default, Hover (4) | `LibraryView.swift:324, 338` |
| 14 | Tab / Primary | Displays / Settings × Selected, Unselected, Pressed, Focused (8) | `SettingsContainerView.swift:143` |
| 15 | Pill Tab Bar / Item | Selected, Unselected, Pressed | `PillTabBar.swift:23` |
| 16 | Pill Tab Bar | Wallpaper, Light & Dark | `PillTabBar.swift:4`, `ScreenCardView.swift:69` |
| 17 | Sidebar Row | Selected, Unselected, Pressed | `PreferencesView.swift:113` |
| 18 | Sidebar Row / Section | General, Playback, Screen Setup, Logs, About × Selected, Unselected (10) | `PreferencesView.swift:7-45` |
| 19 | Control / Switch | On, Off, Disabled | `PreferencesView.swift:470` |
| 20 | Control / Popup | Default, Pressed | `PreferencesView.swift:500`, `ScreenCardView.swift:431`, `LibraryView.swift:75` |
| 21 | Control / Slider | Wide, Compact | `PreferencesView.swift:323`, `ScreenCardView.swift:484` |
| 22 | Control / Spinner | Small | `ScreenCardView.swift:764`, `VideoThumbnailView.swift:81` |
| 23 | Pane Header | Default | `PreferencesView.swift:184` |
| 24 | Settings Row / Toggle | On, Off | `PreferencesView.swift:456` |
| 25 | Settings Row / Picker | Default | `PreferencesView.swift:481` |
| 26 | Settings Row / Slider | Default | `PreferencesView.swift:311` |
| 27 | Settings Row / Note | Default | `PreferencesView.swift:229` |
| 28 | Settings Row / Reset Data | Default | `PreferencesView.swift:257` |
| 29 | Divider | Card, Full | `PreferencesView.swift:450`, `ScreenCardView.swift:65` |
| 30 | Banner / Status | Update, Thermal, Battery, Battery forced, Paused | `SettingsContainerView.swift:211-320` |
| 31 | Banner / Error | Dismissible No (Settings), Yes (Library) | `PreferencesView.swift:515`, `LibraryView.swift:257` |
| 32 | Banner / Tip | Default | `DisplaysView.swift:41` |
| 33 | Banner / File Missing | Default | `ScreenCardView.swift:244` |
| 34 | Banner / Playing | Basic, Apply to All, Quality hint | `ScreenCardView.swift:282` |
| 35 | Banner / Spaces Coach | Default | `ScreenCardView.swift:328` |
| 36 | Toast / Error | Default | `ScreenCardView.swift:165` |
| 37 | Video Thumbnail | Loaded, Loading, No preview, No preview (compact) | `VideoThumbnailView.swift:55-110` |
| 38 | Drop Zone | Wallpaper × Empty, Targeted, Targeted (Reduce Motion), Validating, Assigned, File missing; Light mode and Dark mode × Empty, Targeted, Assigned, File missing (14) | `ScreenCardView.swift:691-943` |
| 39 | Display Header | Empty, Assigned, Light & Dark | `ScreenCardView.swift:363` |
| 40 | Display Settings Row | Muted, Unmuted | `ScreenCardView.swift:419` |
| 41 | Screen Card | Empty, Targeted, Validating, Invalid video, Playing, Playing (2+ displays), Assigned, Assigned (sound on), Light & Dark, Light & Dark (one video), File missing (11) | `ScreenCardView.swift:10-217` |
| 42 | Library Entry | Default, Pressed, Focused | `DisplaysView.swift:197` |
| 43 | Metrics Footer | Default | `DisplaysView.swift:243` |
| 44 | Breathing Dots | Rest, Peak, Reduce Motion | `BreathingDotsView.swift:4` |
| 45 | Empty State / Displays | No displays, Detecting | `DisplaysView.swift:114, 139` |
| 46 | Display Preview Card | Wallpaper, No wallpaper, Small | `ScreenSetupPreviewView.swift:140` |
| 47 | Screen Setup Map | Displays, No displays | `ScreenSetupPreviewView.swift:11-97` |
| 48 | Log Row | Info, Warning, Error, Debug | `LoggerView.swift:159-193` |
| 49 | Log Table | Entries, Empty, Copied | `LoggerView.swift:28-157` |
| 50 | Logs Compact | Collapsed, Expanded | `LoggerView.swift:197-227` |
| 51 | About / Link Row | Default, Pressed, Disabled | `AboutView.swift:106` |
| 52 | About / App Icon | Default | `AboutView.swift:16` |
| 53 | About / First Launch Help | Default | `AboutView.swift:67` |
| 54 | Welcome / Bullet | Film, Displays, Menu bar | `WelcomeSheet.swift:85` |
| 55 | Welcome Sheet | Default | `WelcomeSheet.swift:5` |
| 56 | Library Card | Default, Hover, All displays, File missing | `LibraryView.swift:290-449` |
| 57 | Target Screen Picker | Default | `LibraryView.swift:70` |
| 58 | Empty State / Library | Default | `LibraryView.swift:126` |
| 59 | Menu Bar / Status Item | Default, Open | `Sources/LivelyApp/main.swift:64` |
| 60 | Overlay / Scrim | Default | `SettingsContainerView.swift:61` |
| 61 | Dialog / Alert | Remove wallpaper, Reset Data, Apply to all displays, Remove from library | `ScreenCardView.swift:648, 207`, `PreferencesView.swift:293`, `LibraryView.swift:424, 436` |
| 62 | System / Open Panel | Choose video, Add to library | `ScreenCardView.swift:663`, `LibraryView.swift:195` |
| 63 | System / Save Panel | Default | `LoggerView.swift:242` |

Not separate components: `GlassEffect` (`GlassEffect.swift:4`, the popover's header-view material, drawn as the popover
background), `ViewState` (a property wrapper), `LivelyNotifications` (a notification name).

## 3. Flows

Each flow is a row on the Flows page and a journey in `design/flows.json` (clickable in `design/prototype/`).

| # | Flow | Screens in order | Source |
|---|---|---|---|
| 1 | First run: choose a video | Status item → Welcome → Choose a video → Validating → Playing → Desktop | `main.swift:89-94`, `SettingsContainerView.swift:68-73`, `ScreenCardView.swift:201-206` |
| 2 | First run: not now | Welcome → First run tip → Empty | `SettingsContainerView.swift:74-76`, `DisplaysView.swift:55-57` |
| 3 | Drag a video onto a display | Empty → Drop target → Validating → Playing → Assigned | `ScreenCardView.swift:736-757, 628-645` |
| 4 | A different wallpaper per Space | Playing → Another Space → Choose a video → Validating | `ScreenCardView.swift:332`, `Logic/SpaceMonitor.swift:94` |
| 5 | Same wallpaper on every display | Multiple displays → Playing on 2 displays → Apply to all → All displays assigned | `ScreenCardView.swift:297, 207, 605` |
| 6 | Light and dark wallpapers | Assigned → Light & Dark · One video → Light & Dark | `ScreenCardView.swift:69-130` |
| 7 | Remove a wallpaper | Assigned → Remove wallpaper → Empty | `ScreenCardView.swift:396, 648` |
| 8 | Pause and resume | Assigned → Paused → Assigned | `SettingsContainerView.swift:108-117` |
| 9 | Library: add and apply | Assigned → Library Empty → Add panel → Grid · One display → Assigned | `DisplaysView.swift:197`, `LibraryView.swift:195, 234` |
| 10 | Library: apply to all displays | Grid → Apply to all → All displays assigned | `LibraryView.swift:377, 436, 247` |
| 11 | Library: remove | Grid → Remove from library → Grid · One display | `LibraryView.swift:397, 424` |
| 12 | Library: add error | Library Empty → Add panel → Add error → Library Empty | `LibraryView.swift:209-231, 257` |
| 13 | Change settings | Displays Empty → General → General · Pause on Battery → Playback | `PreferencesView.swift:113, 219, 342` |
| 14 | Battery pause | General · Pause on Battery → Battery pause → Assigned | `Core/WallpaperController.swift:700`, `SettingsContainerView.swift:255` |
| 15 | Check for updates | General → General · Updates on → Update available | `PreferencesView.swift:241`, `main.swift:100`, `SettingsContainerView.swift:281` |
| 16 | Export logs | General → Logs → Logs · Copied → Logs · Save panel → Logs | `LoggerView.swift:77-125, 231-256` |
| 17 | Reset data | General → Reset Data → General | `PreferencesView.swift:269-304` |
| 18 | Screen Setup to Displays | General → Screen Setup → Multiple displays | `ScreenSetupPreviewView.swift:28`, `SettingsContainerView.swift:45` |
| 19 | Recover: no displays detected | No displays → Detecting → Empty | `DisplaysView.swift:164-195`, `Logic/SpaceMonitor.swift:58-71` |
| 20 | Recover: invalid video | Drop target → Invalid video → Choose a video → Validating | `ScreenCardView.swift:637-643` |
| 21 | Recover: file missing | File missing → Choose a video → Validating → Playing | `ScreenCardView.swift:257-269` |
| 22 | Mac running hot | Assigned → Mac running hot → Assigned | `Core/WallpaperController.swift:535`, `SettingsContainerView.swift:249` |
| 23 | Forced battery pause | Assigned → Battery forced pause → Assigned | `SettingsContainerView.swift:257, 274` |

## 4. Modes

| Mode | How the code handles it | Source | In the .fig |
|---|---|---|---|
| Light / Dark / System appearance | `LivelyBrand.adaptive` brand colours, system `NSColor`s; Settings › Appearance forces one | `LivelyBrand.swift:6-26, 105`, `SettingsContainerView.swift:91-94`, `Logic/AppPreferences.swift:294` | "Lively / Colour" variables have `dark (base)` and `light` modes; every screen and state row is shown in both |
| Light & Dark wallpaper | Per display: a light-mode and a dark-mode video, chosen by the effective appearance | `Logic/DynamicWallpaper.swift:45`, `ScreenSetupPreviewView.swift:145` | Screens 19-20, Drop Zone Light/Dark variants |
| Reduce Motion | Every animation is `reduceMotion ? nil : …`; aurora stroke → dashed stroke; dots static; count-up jumps | `LivelyBrand.swift:78-95`, 40+ call sites listed in `design/motion.json` | Motion page "View animations" (each card says what Reduce Motion does); Drop Zone "Targeted (Reduce Motion)", Breathing Dots "Reduce Motion" |
| Multiple displays | One Screen Card per display; Apply to All and the Library target picker appear with 2+ | `DisplaysView.swift:90`, `ScreenCardView.swift:297`, `LibraryView.swift:70, 181` | Screens 15-18, 47; Screen Setup map with three displays in the render |
| Spaces | Config key = display ID + desktop picture URL, so each Space keeps its own wallpaper | `Logic/SpaceMonitor.swift:22-25` | Screen 14, flow 4 |
| Keyboard | ⌘P pause/resume, ⌘Q quit, Esc dismisses welcome; brand focus ring on every custom control | `SettingsContainerView.swift:115, 126`, `WelcomeSheet.swift:42, 81-82`, `FocusChrome.swift` | Focused variants on every button, tab and link set |
| Window sizes | Popover fixed 620 × 580; Library min 600 × 400, opens 800 × 600 and resizes (adaptive 220-280 pt grid) | `SettingsContainerView.swift:21`, `LibraryView.swift:44, 168`, `LibraryWindowPresenter.swift:20` | Popover frames 620 × 580; Library frames 800 × 600 + title bar |
| High contrast | Not handled beyond system colours | n/a | gap (none in code) |

## Counts

- **50 screens** (3 menu bar / desktop, 26 Displays, 14 Settings, 7 Library), each drawn in light and dark: 100 frames.
  29 have a render of the real view; 21 are drawn from code (system panels and alerts, private view state, or
  machine state).
- **63 components** (component sets) with **196 variants**.
- **196 states**: every variant appears as an instance on the States page, in light and dark.
- **23 flows**, 61 links in `flows.json`.
- **8 modes** listed; 7 handled in code and shown, 1 (high contrast) not handled by the code.
