import AppKit
import SwiftUI
import Testing
@testable import LivelyCore

/// Renders the main window and menu bar switcher to PNG. No-op without LIVELY_STUDIO_RENDER_DIR.
/// Run with LIVELY_APPLICATION_SUPPORT and LIVELY_PERF_MODE set so real data is never touched.
@MainActor
@Suite(.serialized)
struct StudioRenderTests {
    @Test func renderStudio() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let out = env["LIVELY_STUDIO_RENDER_DIR"].map({ URL(fileURLWithPath: $0) }),
              env["LIVELY_APPLICATION_SUPPORT"] != nil else { return }
        _ = NSApplication.shared
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        NSApp.applicationIconImage = NSImage(contentsOf: repo.appendingPathComponent("AppIcon.icns"))
        AppPreferences.shared.hasCompletedWelcome = true
        let spaces = SpaceMonitor()
        let store = ConfigStore()
        let controller = WallpaperController(spaceMonitor: spaces, configStore: store)
        defer { controller.tearDown() }
        let library = WallpaperLibraryManager.shared
        if let item = library.items.first, let space = spaces.screenSpaces.first {
            var wallpaper = DynamicWallpaper()
            wallpaper.mode = .staticVideo
            wallpaper.staticURL = library.fileURL(for: item)
            store.assign(dynamicWallpaper: wallpaper, toSpaceKey: space.spaceKey)
        }

        var shots: [(String, CGSize, AnyView)] = []
        for (name, tab) in [("displays", LivelyTab.displays), ("library", .library), ("settings", .settings)] {
            let workspace = WorkspaceModel()
            workspace.tab = tab
            shots.append((name, CGSize(width: LivelyBrand.workspaceWidth, height: LivelyBrand.workspaceHeight),
                          AnyView(SettingsContainerView(spaceMonitor: spaces, configStore: store, workspace: workspace))))
        }
        shots.append(("menubar", CGSize(width: LivelyBrand.popoverWidth, height: 560),
                      AnyView(MenuBarPopoverView(spaceMonitor: spaces, configStore: store))))

        for (name, size, view) in shots {
            for dark in [false, true] {
                let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
                NSApp.appearance = appearance
                let host = NSHostingView(rootView: view.environmentObject(controller).frame(width: size.width, height: size.height))
                host.frame = CGRect(origin: .zero, size: size)
                let w = NSWindow(contentRect: host.frame.offsetBy(dx: -30000, dy: -30000), styleMask: [.borderless], backing: .buffered, defer: false)
                w.isReleasedWhenClosed = false
                w.appearance = appearance
                w.contentView = host
                try await Task.sleep(for: .seconds(env["LIVELY_SIMULATE_BATTERY"] != nil ? 3 : 2))
                host.layoutSubtreeIfNeeded()
                let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
                appearance.performAsCurrentDrawingAppearance { host.cacheDisplay(in: host.bounds, to: rep) }
                try rep.representation(using: .png, properties: [:])!
                    .write(to: out.appendingPathComponent("\(name)-\(dark ? "dark" : "light").png"))
                w.contentView = nil
            }
        }
    }
}
