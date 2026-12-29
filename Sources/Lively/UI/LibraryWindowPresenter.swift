import AppKit
import SwiftUI

/// Tab and sheet state for the single full-size workspace window.
@MainActor
public final class WorkspaceModel: ObservableObject {
    @Published public var tab: LivelyTab = .displays
    @Published public var settingsSection: SettingsSection = .general
    @Published public var isPresentingAddVideo = false
}

/// Owns the one workspace window. Library, Displays, and Settings are tabs,
/// not separate windows.
@MainActor
public final class LibraryWindowController: NSObject, NSWindowDelegate {
    public static let shared = LibraryWindowController()

    public let model = WorkspaceModel()
    /// Closes the menu-bar popover before the workspace comes forward.
    public var onWorkspaceWillOpen: (() -> Void)?

    private var window: NSWindow?
    private var spaceMonitor: SpaceMonitor?
    private var configStore: ConfigStore?
    private var wallpaperController: WallpaperController?
    private var openObserver: NSObjectProtocol?
    private var addVideoObserver: NSObjectProtocol?

    private override init() { super.init() }

    public func attach(
        spaceMonitor: SpaceMonitor,
        configStore: ConfigStore,
        wallpaperController: WallpaperController
    ) {
        self.spaceMonitor = spaceMonitor
        self.configStore = configStore
        self.wallpaperController = wallpaperController
        guard openObserver == nil else { return }

        openObserver = NotificationCenter.default.addObserver(
            forName: .livelyOpenWorkspace,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let tab = notification.userInfo?["tab"] as? String
            let section = notification.userInfo?["section"] as? String
            Task { @MainActor in
                self?.openFromNotification(tab: tab, section: section)
            }
        }

        addVideoObserver = NotificationCenter.default.addObserver(
            forName: .livelyPresentAddVideo,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.presentAddVideo()
            }
        }
    }

    /// Opens this workspace on Library. Does not create a second window.
    public func openLibraryWindow(spaceMonitor: SpaceMonitor, configStore: ConfigStore) {
        self.spaceMonitor = spaceMonitor
        self.configStore = configStore
        open(tab: .library)
    }

    public func open(tab: LivelyTab) {
        onWorkspaceWillOpen?()
        model.tab = tab
        guard let window = ensureWindow() else { return }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    public func closeWorkspace() {
        window?.close()
    }

    public func windowWillClose(_ notification: Notification) {
        window = nil
    }

    private func openFromNotification(tab: String?, section: String?) {
        if section == SettingsSection.playback.rawValue {
            model.settingsSection = .playback
        }
        let resolved: LivelyTab
        switch tab {
        case LivelyTab.library.rawValue: resolved = .library
        case LivelyTab.settings.rawValue: resolved = .settings
        default: resolved = .displays
        }
        open(tab: resolved)
    }

    private func presentAddVideo() {
        guard AppPreferences.shared.hasCompletedWelcome else { return }
        model.isPresentingAddVideo = true
        guard let window = ensureWindow() else { return }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    private func ensureWindow() -> NSWindow? {
        if let window { return window }
        guard let spaceMonitor, let configStore, let wallpaperController else { return nil }
        let window = NSWindow(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: LivelyBrand.workspaceWidth,
                height: LivelyBrand.workspaceHeight
            ),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Lively"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.minSize = NSSize(width: LivelyBrand.workspaceWidth, height: LivelyBrand.workspaceHeight)
        window.setContentSize(NSSize(width: LivelyBrand.workspaceWidth, height: LivelyBrand.workspaceHeight))
        window.center()

        let root = SettingsContainerView(
            spaceMonitor: spaceMonitor,
            configStore: configStore,
            workspace: model
        )
        .environmentObject(wallpaperController)
        .focusEffectDisabled()
        window.contentViewController = NSHostingController(rootView: root)
        self.window = window
        return window
    }
}
