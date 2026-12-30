<p align="center">
  <img src="icon.png" alt="Lively icon" width="128" height="128">
</p>

<h1 align="center">Lively</h1>

<p align="center"><strong>Keep what inspires you in view.</strong></p>

<p align="center">
  <a href="https://github.com/harshabala/Lively/releases/latest">Download for Mac</a> · macOS 14 or later on Apple Silicon · Free and open source
</p>

![Lively playing a different video on each screen](docs/screenshots/displays-light.png)

## Why I made it

I see one window, one song, one scene, and I am gone down a rabbit hole. I wanted my Mac to do that for me on purpose.

A great speech. A product reveal. A SpaceX booster coming home. Every time I open my computer I want to meet one of those again, because it keeps me curious. So Lively plays it behind my desktop icons, quietly, while I get on with the day.

It isn't about having the prettiest wallpaper. It is about keeping something in view that makes you want to look up.

## What it does

- **A video on every screen.** Each display and each Space can have its own.
- **Day and night.** One video in Light mode, another in Dark.
- **A library.** Add a video once and use it anywhere.
- **Right in the menu bar.** Pause or switch in a click.
- **Shuffle,** if you like a surprise.
- **Easy on your battery.** It rests when you can't see it, and pauses when your battery runs low.

## A look around

| Your library | At night |
|---|---|
| ![The library of saved videos](docs/screenshots/library-light.png) | ![Lively in Dark mode](docs/screenshots/displays-dark.png) |

| Switch from the menu bar | Settings |
|---|---|
| ![The menu bar switcher](docs/screenshots/menubar-dark.png) | ![Settings](docs/screenshots/settings-light.png) |

When the battery runs low, you watch it drain and turn amber, and the video rests until you plug in.

![Paused to save battery](docs/screenshots/battery-light.png)

## Install

1. Download **Lively** from the [latest release](https://github.com/harshabala/Lively/releases/latest).
2. Drag it into **Applications**.
3. Open it and look in your **menu bar**, top right.

Lively isn't notarized by Apple, so macOS may block it the first time. Run this once:

```bash
xattr -dr com.apple.quarantine /Applications/Lively.app
```

Or with Homebrew:

```bash
brew tap harshabala/lively https://github.com/harshabala/Lively
brew install --cask lively
```

## Get started

1. Click **Add Video**, or drop one onto the window.
2. Choose the screen it should play on.
3. That's it.

Use MP4, MOV or M4V files with H.264 or HEVC video. Add talks and films you have the right to use.

Want something to begin with? The [latest release](https://github.com/harshabala/Lively/releases/latest) has six free nature clips to download ([who made them](docs/VIDEO_CREDITS.md)).

## Good to know

- Everything stays on your Mac. No account, no analytics. Lively checks GitHub for a new version once a day, and you can turn that off ([privacy](PRIVACY.md)).
- A 4K video asks more of your Mac than a 1080p one. If it gets warm, use the smaller one.
- Two Spaces on the same screen with the same desktop picture share one video.
- Lively isn't on the App Store, because drawing behind your desktop icons isn't allowed in its sandbox.
- If a video goes missing, you see your normal desktop picture.

## Build it yourself

```bash
./package.sh
open /private/tmp/LivelyOutput/Lively.app
```

Lively is native Swift with no third-party libraries. It needs Xcode or the Command Line Tools. Run `./test.sh` for the tests. More in [ARCHITECTURE.md](ARCHITECTURE.md), [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE). Made by [Harsha Balakrishnan](https://github.com/harshabala).
