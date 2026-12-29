<p align="center">
  <img src="icon.png" alt="Lively icon" width="128" height="128">
</p>

# Lively

[![License: MIT](https://img.shields.io/badge/License-MIT-teal.svg)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue.svg)](https://www.apple.com/macos/)
[![Release](https://img.shields.io/github/v/release/harshabala/lively)](https://github.com/harshabala/lively/releases)

**Your Mac, but it moves.**

Why I made it: every time I open my computer, I want to relive an inspiring speech, a great product presentation or a SpaceX launch. It keeps me curious.

Lively plays a video behind your desktop icons. Pick one for each screen and each Space. It lives in the menu bar, works offline and needs no account.

![Lively showing a video on a display](docs/screenshots/displays-light.png)

| Library | Dark mode |
|---|---|
| ![Library of saved videos](docs/screenshots/library-light.png) | ![Lively in dark mode](docs/screenshots/displays-dark.png) |

| Menu bar | Low battery |
|---|---|
| ![Menu bar switcher](docs/screenshots/menubar-dark.png) | ![Paused to save battery](docs/screenshots/battery-light.png) |

## What you get

- **One video per screen.** Each display and Space can have its own.
- **Light and Dark.** Show one video by day and another at night.
- **A library.** Add a video once, use it anywhere.
- **Kind to your battery.** Below your chosen level it pauses, the battery drains on screen and turns amber. Plug in and it plays again.
- **Quick switching.** Change wallpaper from the menu bar.
- **Shuffle.** Let the library change your wallpaper on a timer.

Want something to start with? Run `./scripts/get-starter-videos.sh` for six free nature clips (needs ffmpeg) ([credits](docs/VIDEO_CREDITS.md)).

## Install

1. Download the latest **DMG** or **zip** from [Releases](https://github.com/harshabala/Lively/releases/latest).
2. Drag **Lively.app** into **Applications**.
3. Open Lively. Look for it in the **menu bar** (top right).

### If macOS blocks the app

Lively is signed for local use, not notarized by Apple. After install, run once:

```bash
xattr -dr com.apple.quarantine /Applications/Lively.app
```

Or right-click **Lively.app** → **Open** → confirm.

### Homebrew

```bash
brew tap harshabala/lively https://github.com/harshabala/Lively
brew install --cask lively
```

## How to use

1. Open Lively and click **Add Video**, or drop a video onto the window.
2. Pick the screen it should play on.
3. That's it. The menu bar icon lets you pause or switch.

MP4, MOV and M4V files with H.264 or HEVC video work.

Lively stops decoding when you can't see the video: screen locked or asleep, screen saver on, or a full-screen window on top. **Resume Anyway** on a low battery lasts until you plug in.

If a video file goes missing, that screen shows your normal desktop picture.

## What it is

| | |
|---|---|
| Platform | macOS 14+ |
| Stack | Native Swift. No third-party libraries. |
| Privacy | Works offline. Checks GitHub for updates once a day; you can turn that off. |
| License | [MIT](LICENSE) |

## Limits

- **Codecs:** H.264 and HEVC only
- **Files:** `.mp4`, `.mov`, `.m4v`
- **Not App Store:** needs desktop-layer access the sandbox does not allow
- **Not notarized:** clear quarantine once after download (see Install)
- **Spaces** are told apart by their macOS desktop picture. Two Spaces on the same display with the same desktop picture share one clip.
- **No playlists** yet (the library can shuffle on a timer)
- **Updates:** Lively offers **Update & Relaunch**; nothing installs without your click

## Build from source

```bash
./package.sh
open /private/tmp/LivelyOutput/Lively.app
```

DMG with drag-to-Applications:

```bash
./scripts/make-dmg.sh
```

Needs Xcode or Command Line Tools.

## Develop and test

Lively is a Swift package (`LivelyCore` library, `LivelyApp` executable, `LivelyTests`).

```bash
swift build      # debug build
swift test       # unit tests (CI runs the same on macOS 15 / Xcode 26.3)
```

With Command Line Tools only (no Xcode), use `./test.sh`. `./scripts/check_hygiene.sh` runs repo checks. See [CONTRIBUTING.md](CONTRIBUTING.md).

Release packaging lives in `scripts/release.sh` (`--dry-run` builds without publishing); `scripts/smoke_verify.sh` smoke-checks a built app.

## Privacy

Assignments stay on your Mac. Security-scoped bookmarks remember the files you chose. No analytics. The only network use is **Check for Updates** (on by default, can be turned off), which asks GitHub once a day for the latest version and downloads it only when you click Update & Relaunch. Note: Lively is not sandboxed (it has to draw below the desktop icons), so this is a promise kept by the code rather than enforced by an entitlement.

Full policy: [PRIVACY.md](PRIVACY.md). Problems? Settings > Logs > Download Logs creates a redacted report (no file paths) you can attach to an issue.

## More documentation

[ARCHITECTURE.md](ARCHITECTURE.md), [CONTRIBUTING.md](CONTRIBUTING.md), [SECURITY.md](SECURITY.md), [docs/RELEASING.md](docs/RELEASING.md), [docs/SANDBOX_READINESS.md](docs/SANDBOX_READINESS.md), [docs/PERFORMANCE.md](docs/PERFORMANCE.md), [docs/PRODUCTION_READINESS.md](docs/PRODUCTION_READINESS.md).

## License

MIT. See [LICENSE](LICENSE).
