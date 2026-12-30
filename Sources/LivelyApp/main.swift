import AppKit
import Combine
import SwiftUI
import LivelyCore

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }

    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var eventMonitor: Any?

    // Core services — lazy so init order is explicit
    private let spaceMonitor = SpaceMonitor()
    private let configStore = ConfigStore()
    private lazy var wallpaperController = WallpaperController(
        spaceMonitor: spaceMonitor,
        configStore: configStore
    )

    private let runMarker = RunMarker.default
    private var dockPolicyObservation: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        PerfSignposts.interval(PerfSignposts.launch) {
            if runMarker.begin() {
                LogStore.shared.previousRunEndedUncleanly = true
                LivelyLogger.config.error("Previous run ended unexpectedly (crash, force quit or power loss)")
            }
            // Menu bar only unless the user asked for a Dock icon. Applies changes live.
            dockPolicyObservation = AppPreferences.shared.$menuBarOnly.sink { menuBarOnly in
                NSApp.setActivationPolicy(menuBarOnly ? .accessory : .regular)
            }

            // Warm up the controller (triggers initial wallpaper load for all screens)
            _ = wallpaperController

            setupMenuBar()

            let request = PerfHarness.Request.parse()
            if request.mode != .off {
                PerfHarness.apply(
                    request,
                    spaceMonitor: spaceMonitor,
                    configStore: configStore,
                    wallpaperController: wallpaperController
                )
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        removeEventMonitor()
        wallpaperController.tearDown()
        configStore.flushPendingPersist()
        runMarker.end()
    }

    // MARK: - Menu Bar

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            LivelyFonts.register()
            if let glyph = Ph.character(for: "film-strip"), let font = NSFont(name: "Phosphor", size: 15) {
                let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: font,
                        .foregroundColor: NSColor.black
                    ]
                    let text = glyph as NSString
                    let textSize = text.size(withAttributes: attrs)
                    let origin = NSPoint(
                        x: (rect.width - textSize.width) / 2,
                        y: (rect.height - textSize.height) / 2
                    )
                    text.draw(at: origin, withAttributes: attrs)
                    return true
                }
                image.isTemplate = true
                image.accessibilityDescription = "Lively"
                button.image = image
            } else {
                button.image = NSImage(systemSymbolName: "play.tv.fill", accessibilityDescription: "Lively")
            }
            button.toolTip = "Lively — video wallpapers"
            button.action = #selector(togglePopover(_:))
            button.target = self
        }

        LibraryWindowController.shared.attach(
            spaceMonitor: spaceMonitor,
            configStore: configStore,
            wallpaperController: wallpaperController
        )
        LibraryWindowController.shared.onWorkspaceWillOpen = { [weak self] in
            self?.closePopover(nil)
        }

        popover = NSPopover()
        popover.behavior = .transient
        popover.delegate = self
        // Width matches LivelyBrand.popoverWidth. The brand enum is internal to LivelyCore.
        popover.contentSize = NSSize(width: 400, height: 560)

        // Start Minimized off → open the workspace, not the popover.
        if !AppPreferences.shared.startMinimized {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                LibraryWindowController.shared.open(tab: .displays)
            }
        }

        // Apply saved appearance (Light / Dark / System) before first paint.
        AppPreferences.applyAppAppearance(AppPreferences.shared.appearance)

        let perfMode = PerfHarness.Request.parse().mode
        if perfMode == .off {
            // Lively stays running for days, so check again daily.
            Task {
                while !Task.isCancelled {
                    await UpdateChecker.shared.checkIfEnabled()
                    try? await Task.sleep(for: .seconds(86_400))
                }
            }
        }
    }

    /// The popover's views are built on open and dropped on close. Kept alive,
    /// their looping animations go on using CPU while nothing is on screen.
    private func makePopoverContent() -> NSViewController {
        let view = MenuBarPopoverView(spaceMonitor: spaceMonitor, configStore: configStore)
            .environmentObject(wallpaperController)
            .focusEffectDisabled()
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = [.preferredContentSize]
        return hosting
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        if popover.isShown {
            closePopover(sender)
        } else {
            showPopover(sender)
        }
    }

    private func showPopover(_ sender: AnyObject?) {
        if let button = statusItem.button {
            popover.contentViewController = makePopoverContent()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: NSRectEdge.minY)
            
            // Close popover when clicking outside. Replace any previous monitor:
            // a transient popover can close itself without going through
            // closePopover, which used to leak one global monitor per open.
            removeEventMonitor()
            eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
                if let self = self, self.popover.isShown {
                    self.closePopover(event)
                }
            }
        }
    }

    private func closePopover(_ sender: AnyObject?) {
        popover.performClose(sender)
        removeEventMonitor()
    }

    private func removeEventMonitor() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
    }

    // MARK: - NSPopoverDelegate

    nonisolated func popoverDidClose(_ notification: Notification) {
        MainActor.assumeIsolated {
            removeEventMonitor()
            popover.contentViewController = nil
        }
    }
}

// Entry point
AppDelegate.main()
