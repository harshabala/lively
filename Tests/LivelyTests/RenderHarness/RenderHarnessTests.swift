// Design render harness (test target only; product code is untouched).
//
// Renders the real SwiftUI views offscreen, in light and dark appearance, with
// fixture data, to design/renders/<name>.<light|dark>.png. It never launches the
// app, never shows a window on screen and never asks for a permission.
//
//   LIVELY_RENDER_DIR=$PWD/design/renders LIVELY_PERF_MODE=render \
//     swift test --filter RenderHarness
//
// LIVELY_PERF_MODE isolates AppPreferences in its own purged defaults suite
// (the product's existing perf hook). Without LIVELY_RENDER_DIR the test is a no-op,
// so a normal `swift test` is unaffected.
//
// How it works: each view is hosted in an NSHostingView inside a borderless
// NSWindow that is never ordered on screen, its appearance set to aqua/darkAqua.
// After a short settle (thumbnails load from fixture clips) the view is drawn
// with cacheDisplay(in:to:). NSHostingView (not ImageRenderer) is used because
// ImageRenderer cannot draw AppKit-backed controls (Toggle, Picker, Slider) or
// NSVisualEffectView. Private view state (selected tab, hover, drop targeting) cannot
// be driven from outside, so those states are drawn from code. Root animations are disabled so every
// snapshot is the settled end state.

import AppKit
import AVFoundation
import SwiftUI
import Testing
@testable import LivelyCore

@MainActor
@Suite(.serialized)
struct RenderHarness {
    static let outDir: URL? = ProcessInfo.processInfo.environment["LIVELY_RENDER_DIR"].map {
        URL(fileURLWithPath: $0, isDirectory: true)
    }
    static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    @Test func renderAllScreensAndComponents() async throws {
        guard let outDir = Self.outDir else { return }
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let r = try await Renderer(outDir: outDir, repoRoot: Self.repoRoot)
        defer { r.cleanUp() }
        let only = ProcessInfo.processInfo.environment["LIVELY_RENDER_ONLY"].flatMap { $0.isEmpty ? nil : $0 }
        for job in r.jobs() where only == nil || job.name.contains(only!) {
            for dark in [false, true] {
                try await r.render(job, dark: dark)
            }
        }
        try r.writeManifest()
    }
}

// MARK: - Renderer

@MainActor
final class Renderer {
    struct Job {
        let name: String
        let size: CGSize
        var source: String
        var settle: Double = 1.2
        /// Runs synchronously right before the snapshot (after the settle).
        var beforeSnapshot: (() -> Void)? = nil
        var syncSnapshot = false
        let make: () -> AnyView
    }

    let outDir: URL
    let tmp: URL
    let videos: [String: URL]
    let prefs = AppPreferences.shared
    let controller: WallpaperController
    let pausedController: WallpaperController
    private var manifest: [[String: Any]] = []
    private var keepAlive: [AnyObject] = []

    init(outDir: URL, repoRoot: URL) async throws {
        self.outDir = outDir
        tmp = FileManager.default.temporaryDirectory.appendingPathComponent("lively-render-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        _ = NSApplication.shared
        if let icon = NSImage(contentsOf: repoRoot.appendingPathComponent("AppIcon.icns")) {
            NSApp.applicationIconImage = icon
            icon.setName(NSImage.applicationIconName)  // AboutView loads NSImage(named: applicationIconName)
        }
        BundleInfoSwizzle.install(appInfoPlist: repoRoot.appendingPathComponent("Info.plist"))
        // Fixture metrics: 12 active days, already counted today so assignments don't bump it.
        let day = DateFormatter()
        day.dateFormat = "yyyy-MM-dd"
        day.locale = Locale(identifier: "en_US_POSIX")
        UserDefaults.standard.set(12, forKey: "days_with_wallpaper_active")
        UserDefaults.standard.set(day.string(from: Date()), forKey: "last_wallpaper_active_date")
        videos = try await FixtureVideos.make(in: tmp.appendingPathComponent("videos"))
        // Poster frames of the fixture clips, used as image fills in the .fig (video stills).
        for (name, url) in videos {
            let gen = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            let (cg, _) = try await gen.image(at: CMTime(seconds: 1, preferredTimescale: 600))
            let slug = name.lowercased().replacingOccurrences(of: " ", with: "-")
            try NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!
                .write(to: outDir.appendingPathComponent("fixture-clip-\(slug).png"))
        }
        // Controllers get their own empty store, so they never open a wallpaper window.
        let ctlStore = ConfigStore(configFileURL: tmp.appendingPathComponent("controller.json"))
        let ctlMonitor = fixtureSpaceMonitor([FixtureDisplays.builtIn])
        prefs.pauseOnBattery = false
        controller = WallpaperController(spaceMonitor: ctlMonitor, configStore: ctlStore)
        pausedController = WallpaperController(spaceMonitor: ctlMonitor, configStore: ctlStore)
        pausedController.togglePause()
        keepAlive += [ctlStore, ctlMonitor]
    }

    func cleanUp() {
        controller.tearDown()
        pausedController.tearDown()
        try? FileManager.default.removeItem(at: tmp)
        UserDefaults(suiteName: "com.lively.app.perf")?.removePersistentDomain(forName: "com.lively.app.perf")
        for key in ["wallpaper_applied_once", "days_with_wallpaper_active", "last_wallpaper_active_date"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    // MARK: Fixture state

    private func resetPrefs(welcome: Bool = true, tip: Bool = true, coach: Bool = true) {
        prefs.resetToDefaults()
        prefs.pauseOnBattery = false
        prefs.hasCompletedWelcome = welcome
        prefs.hasDismissedDisplaysTip = tip
        prefs.hasSeenSpacesCoach = coach
    }

    private func store() -> ConfigStore {
        let s = ConfigStore(configFileURL: tmp.appendingPathComponent("config-\(UUID().uuidString).json"))
        keepAlive.append(s)
        return s
    }

    /// A per-render copy of a fixture clip (so "missing file" can delete it).
    private func clip(_ name: String) -> URL {
        let src = videos[name]!
        let dir = tmp.appendingPathComponent("clips-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let dst = dir.appendingPathComponent(src.lastPathComponent)
        try? FileManager.default.copyItem(at: src, to: dst)
        return dst
    }

    private func assign(_ store: ConfigStore, _ space: ScreenSpace, staticVideo: String? = nil,
                        light: String? = nil, dark: String? = nil, missing: Bool = false, muted: Bool = true) {
        var w = DynamicWallpaper()
        if let staticVideo {
            w.mode = .staticVideo
            w.staticURL = clip(staticVideo)
        } else {
            w.mode = .appearance
            w.lightURL = light.map(clip)
            w.darkURL = dark.map(clip)
        }
        w.isMuted = muted
        w.volume = muted ? 0 : 0.6
        store.assign(dynamicWallpaper: w, toSpaceKey: space.spaceKey)
        if missing, let url = w.staticURL ?? w.lightURL {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func monitor(_ screens: [NSScreen]) -> SpaceMonitor {
        let m = fixtureSpaceMonitor(screens)
        keepAlive.append(m)
        return m
    }

    private func library(_ names: [String], missing: Set<String> = []) -> WallpaperLibraryManager {
        let dir = tmp.appendingPathComponent("library-\(UUID().uuidString)")
        let lib = WallpaperLibraryManager(libraryDir: dir)
        for name in names.reversed() {
            if let item = try? lib.add(from: videos[name]!), missing.contains(name) {
                try? FileManager.default.removeItem(at: lib.fileURL(for: item))
            }
        }
        keepAlive.append(lib)
        return lib
    }

    // MARK: Jobs

    /// The Settings tab's content area: the popover minus its 68 pt top chrome. The tab
    /// selection is private view state, so Settings panes render PreferencesView directly.
    static let settingsPane = CGSize(width: 620, height: 512)
    static let popover = SettingsContainerView.windowSize
    static let ui = "Sources/Lively/UI/"

    func popover(_ name: String, screens: [NSScreen] = [FixtureDisplays.builtIn], paused: Bool = false,
                 welcome: Bool = true, tip: Bool = true, settle: Double = 1.4,
                 source: String = "SettingsContainerView.swift",
                 setup: @escaping (ConfigStore, [ScreenSpace]) -> Void = { _, _ in }) -> Job {
        Job(name: name, size: Self.popover, source: Self.ui + source, settle: settle) { [self] in
            resetPrefs(welcome: welcome, tip: tip)
            let m = monitor(screens), s = store()
            setup(s, m.screenSpaces)
            return AnyView(SettingsContainerView(spaceMonitor: m, configStore: s, workspace: WorkspaceModel())
                .environmentObject(paused ? pausedController : controller))
        }
    }

    func jobs() -> [Job] {
        let b = FixtureDisplays.builtIn, st = FixtureDisplays.studio, pt = FixtureDisplays.portrait
        var j: [Job] = []

        // ---- Menu bar popover: Displays tab ----
        j.append(popover("screen-popover-welcome", welcome: false, tip: false))
        j.append(popover("screen-displays-first-run-tip", tip: false, source: "DisplaysView.swift"))
        j.append(popover("screen-displays-empty", source: "DisplaysView.swift"))
        j.append(popover("screen-displays-assigned", source: "DisplaysView.swift") { [self] s, sp in
            assign(s, sp[0], staticVideo: "Ocean Drift") })
        j.append(popover("screen-displays-assigned-sound", source: "ScreenCardView.swift") { [self] s, sp in
            assign(s, sp[0], staticVideo: "Dune Sunset", muted: false) })
        j.append(popover("screen-displays-multi", screens: [b, st], source: "DisplaysView.swift") { [self] s, sp in
            assign(s, sp[0], staticVideo: "Ocean Drift") })
        j.append(popover("screen-displays-light-dark", source: "ScreenCardView.swift") { [self] s, sp in
            assign(s, sp[0], light: "Aurora Loop", dark: "City Rain") })
        j.append(popover("screen-displays-light-dark-half", source: "ScreenCardView.swift") { [self] s, sp in
            assign(s, sp[0], light: "Aurora Loop") })
        j.append(popover("screen-displays-missing-file", source: "ScreenCardView.swift") { [self] s, sp in
            assign(s, sp[0], staticVideo: "Forest Mist", missing: true) })
        j.append(popover("screen-displays-paused", paused: true) { [self] s, sp in
            assign(s, sp[0], staticVideo: "Ocean Drift") })
        j.append(popover("screen-displays-no-displays", screens: [], settle: 1.2, source: "DisplaysView.swift"))
        var detecting = popover("screen-displays-detecting", screens: [], settle: 1.2, source: "DisplaysView.swift")
        detecting.syncSnapshot = true
        detecting.beforeSnapshot = {
            // SpaceMonitor.handleSpaceChange sets isRefreshing synchronously; snapshot before its task runs.
            NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        }
        j.append(detecting)

        // ---- Menu bar popover: Settings tab (PreferencesView, one job per section) ----
        func settings(_ name: String, _ section: SettingsSection, screens: [NSScreen] = [b], settle: Double = 1.2,
                      source: String = "PreferencesView.swift", setup: @escaping (ConfigStore, [ScreenSpace]) -> Void = { _, _ in }) -> Job {
            Job(name: name, size: Self.settingsPane, source: Self.ui + source, settle: settle) { [self] in
                resetPrefs()
                let m = monitor(screens), s = store()
                setup(s, m.screenSpaces)
                return AnyView(PreferencesView(spaceMonitor: m, configStore: s, section: .constant(section), onOpenDisplays: {})
                    .background(LivelyBrand.background))
            }
        }
        j.append(settings("screen-settings-general", .general))
        j.append(settings("screen-settings-general-battery", .general) { [self] _, _ in prefs.pauseOnBattery = true })
        j.append(settings("screen-settings-playback", .playback))
        j.append(settings("screen-settings-screen-setup", .screenSetup, screens: [b, st, pt], source: "ScreenSetupPreviewView.swift") { [self] s, sp in
            assign(s, sp[0], staticVideo: "Ocean Drift"); assign(s, sp[1], staticVideo: "Aurora Loop") })
        j.append(settings("screen-settings-screen-setup-empty", .screenSetup, screens: [], settle: 0.4, source: "ScreenSetupPreviewView.swift"))
        j.append(settings("screen-settings-logs", .logs, source: "LoggerView.swift") { _, _ in seedFixtureLogs() })
        j.append(settings("screen-settings-logs-empty", .logs, source: "LoggerView.swift") { _, _ in LogStore.shared.clear() })
        j.append(settings("screen-settings-about", .about, source: "AboutView.swift"))

        // ---- Wallpaper Library window (800×600, LibraryWindowPresenter.swift) ----
        let libSize = CGSize(width: 800, height: 600)
        j.append(Job(name: "screen-library-empty", size: libSize, source: Self.ui + "LibraryView.swift") { [self] in
            AnyView(LibraryView(spaceMonitor: monitor([b]), configStore: store(), libraryManager: library([])))
        })
        j.append(Job(name: "screen-library-grid", size: libSize, source: Self.ui + "LibraryView.swift", settle: 1.8) { [self] in
            AnyView(LibraryView(spaceMonitor: monitor([b, st]), configStore: store(),
                                libraryManager: library(["Ocean Drift", "Aurora Loop", "City Rain", "Forest Mist", "Dune Sunset"],
                                                        missing: ["Forest Mist"])))
        })
        j.append(Job(name: "screen-library-grid-single-display", size: libSize, source: Self.ui + "LibraryView.swift", settle: 1.8) { [self] in
            AnyView(LibraryView(spaceMonitor: monitor([b]), configStore: store(),
                                libraryManager: library(["Ocean Drift", "Aurora Loop", "City Rain"])))
        })

        // ---- Components on their own ----
        j.append(Job(name: "component-welcome-sheet", size: CGSize(width: 460, height: 320), source: Self.ui + "WelcomeSheet.swift") {
            AnyView(WelcomeSheet(onChooseVideo: {}, onDismiss: {}).padding(20))
        })
        let cardW = CGSize(width: 572, height: 1)
        for (suffix, setup) in [
            ("empty", { (_: RenderHarnessCard) in }),
            ("assigned", { (c: RenderHarnessCard) in c.assign(staticVideo: "Ocean Drift") }),
            ("light-dark", { (c: RenderHarnessCard) in c.assign(light: "Aurora Loop", dark: "City Rain") }),
            ("missing-file", { (c: RenderHarnessCard) in c.assign(staticVideo: "Forest Mist", missing: true) }),
        ] as [(String, (RenderHarnessCard) -> Void)] {
            j.append(Job(name: "component-screen-card-\(suffix)", size: CGSize(width: cardW.width + 24, height: 420),
                         source: Self.ui + "ScreenCardView.swift") { [self] in
                resetPrefs()
                let spaces = fixtureSpaces([b, st]), s = store(), m = monitor([b, st])
                setup(RenderHarnessCard(assign: { sv, l, d, miss in self.assign(s, spaces[0], staticVideo: sv, light: l, dark: d, missing: miss) }))
                return AnyView(ScreenCardView(space: spaces[0], configStore: s, spaceMonitor: m, displayIndex: 1, isPrimaryDisplay: true)
                    .environmentObject(controller).padding(12).frame(maxHeight: .infinity, alignment: .top))
            })
        }
        for (suffix, mode) in [("wallpaper", DynamicMode.staticVideo), ("light-dark", .appearance)] {
            j.append(Job(name: "component-pill-tab-bar-\(suffix)", size: CGSize(width: 300, height: 64), source: Self.ui + "PillTabBar.swift") {
                AnyView(PillTabBar(tabs: [("Wallpaper", DynamicMode.staticVideo), ("Light & Dark", DynamicMode.appearance)],
                                   selection: .constant(mode)).padding(12))
            })
        }
        j.append(Job(name: "component-breathing-dots", size: CGSize(width: 80, height: 40), source: Self.ui + "BreathingDotsView.swift") {
            AnyView(BreathingDotsView().padding(12))
        })
        j.append(Job(name: "component-video-thumbnail-loaded", size: CGSize(width: 240, height: 114), source: Self.ui + "VideoThumbnailView.swift") { [self] in
            AnyView(VideoThumbnailView(url: videos["Ocean Drift"]!).padding(12))
        })
        j.append(Job(name: "component-video-thumbnail-no-preview", size: CGSize(width: 240, height: 114), source: Self.ui + "VideoThumbnailView.swift") { [self] in
            AnyView(VideoThumbnailView(url: tmp.appendingPathComponent("not-a-video.mp4")).padding(12))
        })
        var loading = Job(name: "component-video-thumbnail-loading", size: CGSize(width: 240, height: 114),
                          source: Self.ui + "VideoThumbnailView.swift", settle: 0) { [self] in
            AnyView(VideoThumbnailView(url: videos["City Rain"]!.appendingPathExtension("loading")).padding(12))
        }
        loading.syncSnapshot = true
        j.append(loading)
        for (suffix, names, missing, multi) in [("default", ["Ocean Drift"], Set<String>(), false),
                                                ("all-displays", ["Aurora Loop"], [], true),
                                                ("file-missing", ["Forest Mist"], ["Forest Mist"], true)] {
            j.append(Job(name: "component-library-card-\(suffix)", size: CGSize(width: 284, height: 240), source: Self.ui + "LibraryView.swift", settle: 1.5) { [self] in
                let lib = library(names, missing: missing), item = lib.items[0]
                return AnyView(LibraryCard(item: item, fileURL: lib.resolvedURL(for: item), onApply: { _ in }, onApplyAll: { _ in },
                                           showApplyAll: multi, onRemove: {}).padding(12))
            })
        }
        j.append(Job(name: "component-screen-setup-preview", size: CGSize(width: 452, height: 320), source: Self.ui + "ScreenSetupPreviewView.swift") { [self] in
            let m = monitor([b, st, pt]), s = store()
            assign(s, m.screenSpaces[0], staticVideo: "Ocean Drift"); assign(s, m.screenSpaces[2], staticVideo: "Dune Sunset")
            return AnyView(ScreenSetupPreviewView(spaceMonitor: m, configStore: s, onManageDisplay: {}).padding(12))
        })
        j.append(Job(name: "component-screen-setup-preview-empty", size: CGSize(width: 452, height: 200), source: Self.ui + "ScreenSetupPreviewView.swift", settle: 0.4) { [self] in
            AnyView(ScreenSetupPreviewView(spaceMonitor: monitor([]), configStore: store(), onManageDisplay: {}).padding(12))
        })
        j.append(Job(name: "component-logger-compact", size: CGSize(width: 452, height: 64), source: Self.ui + "LoggerView.swift") {
            AnyView(LoggerView(embeddedInSettings: false).padding(12))
        })
        j.append(Job(name: "component-about-view", size: CGSize(width: 452, height: 560), source: Self.ui + "AboutView.swift") {
            AnyView(AboutView().padding(12))
        })
        return j
    }

    // MARK: Snapshot

    func render(_ job: Job, dark: Bool) async throws {
        let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
        NSApp.appearance = appearance
        let fixedHeight = job.size.height > 1
        let root = job.make()
            .frame(width: job.size.width, height: fixedHeight ? job.size.height : nil, alignment: .topLeading)
            .background(LivelyBrand.background)
            .transaction { $0.animation = nil; $0.disablesAnimations = true }
        let host = NSHostingView(rootView: root)
        host.frame = CGRect(origin: .zero, size: job.size)
        let window = NSWindow(contentRect: CGRect(x: -30000, y: -30000, width: job.size.width, height: job.size.height),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = appearance
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        try await Task.sleep(for: .milliseconds(50))
        if job.settle > 0 { try await Task.sleep(for: .milliseconds(Int(job.settle * 1000))) }
        job.beforeSnapshot?()
        host.layoutSubtreeIfNeeded()
        if !job.syncSnapshot { try await Task.sleep(for: .milliseconds(60)) }
        host.layoutSubtreeIfNeeded()

        let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
        appearance.performAsCurrentDrawingAppearance { host.cacheDisplay(in: host.bounds, to: rep) }
        let file = outDir.appendingPathComponent("\(job.name).\(dark ? "dark" : "light").png")
        try rep.representation(using: .png, properties: [:])!.write(to: file)
        window.contentView = nil
        window.close()
        if !dark {
            manifest.append(["name": job.name, "source": job.source, "width": job.size.width, "height": job.size.height,
                             "files": ["\(job.name).light.png", "\(job.name).dark.png"]])
        }
    }

    func writeManifest() throws {
        // A filtered run (LIVELY_RENDER_ONLY) keeps the entries it did not re-render.
        let url = outDir.appendingPathComponent("manifest.json")
        if let old = try? JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any],
           let entries = old["renders"] as? [[String: Any]] {
            let fresh = Set(manifest.compactMap { $0["name"] as? String })
            manifest = entries.filter { !fresh.contains($0["name"] as? String ?? "") } + manifest
            manifest.sort { ($0["name"] as? String ?? "") < ($1["name"] as? String ?? "") }
        }
        let data = try JSONSerialization.data(withJSONObject: ["generatedBy": "Tests/LivelyTests/RenderHarness", "renders": manifest],
                                              options: [.prettyPrinted, .sortedKeys])
        try data.write(to: outDir.appendingPathComponent("manifest.json"))
    }
}

/// Small helper so card jobs can describe their fixture assignment.
struct RenderHarnessCard {
    let assign: (String?, String?, String?, Bool) -> Void
    func assign(staticVideo: String? = nil, light: String? = nil, dark: String? = nil, missing: Bool = false) {
        assign(staticVideo, light, dark, missing)
    }
}
