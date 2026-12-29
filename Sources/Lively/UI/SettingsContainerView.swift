import SwiftUI
import AppKit

public enum LivelyTab: String, Hashable {
    case displays
    case library
    case settings
}

public struct SettingsContainerView: View {
    @ObservedObject public var spaceMonitor: SpaceMonitor
    public let configStore: ConfigStore
    @ObservedObject public var workspace: WorkspaceModel
    @EnvironmentObject var wallpaperController: WallpaperController
    @ObservedObject private var preferences = AppPreferences.shared
    @ObservedObject private var updateChecker = UpdateChecker.shared

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @ViewState private var hideUpdate = false
    @ViewState private var batteryPulse = false

    /// Default workspace size. The window is resizable above this.
    public static let windowSize = CGSize(
        width: LivelyBrand.workspaceWidth,
        height: LivelyBrand.workspaceHeight
    )

    public init(spaceMonitor: SpaceMonitor, configStore: ConfigStore, workspace: WorkspaceModel) {
        self.spaceMonitor = spaceMonitor
        self.configStore = configStore
        self.workspace = workspace
    }

    public var body: some View {
        ZStack {
            VStack(spacing: 0) {
                header
                VStack(spacing: 0) {
                    statusBanners
                    tabBody
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .animation(reduceMotion ? nil : LivelyBrand.Motion.normal, value: updateChecker.availableVersion)
                .animation(reduceMotion ? nil : updateBannerAnimation, value: hideUpdate)
                .animation(reduceMotion ? nil : LivelyBrand.Motion.normal, value: isEnergyPaused)
            }
            .disabled(!preferences.hasCompletedWelcome)
            .allowsHitTesting(preferences.hasCompletedWelcome)
            .accessibilityHidden(!preferences.hasCompletedWelcome)

            if !preferences.hasCompletedWelcome {
                Color.black.opacity(0.28)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .accessibilityHidden(true)

                WelcomeSheet(
                    onChooseVideo: {
                        preferences.hasCompletedWelcome = true
                        preferences.hasDismissedDisplaysTip = true
                        workspace.tab = .displays
                        NotificationCenter.default.post(name: .livelyRequestFirstVideoPick, object: nil)
                    },
                    onDismiss: {
                        preferences.hasCompletedWelcome = true
                    }
                )
                .transition(LivelyBrand.contentTransition)
                .zIndex(20)
            }
        }
        .frame(
            minWidth: Self.windowSize.width,
            maxWidth: .infinity,
            minHeight: Self.windowSize.height,
            maxHeight: .infinity,
            alignment: .top
        )
        .background(LivelyBrand.background)
        .ignoresSafeArea(edges: .top)
        .preferredColorScheme(preferences.appearance.colorScheme)
        .onChange(of: preferences.appearance) { _, newValue in
            AppPreferences.applyAppAppearance(newValue)
        }
        .onChange(of: updateChecker.availableVersion) { _, _ in
            hideUpdate = false
        }
        .onAppear { syncBatteryPulse() }
        .onChange(of: isEnergyPaused) { _, _ in syncBatteryPulse() }
        .onChange(of: reduceMotion) { _, _ in syncBatteryPulse() }
        .animation(reduceMotion ? nil : LivelyBrand.Motion.normal, value: preferences.hasCompletedWelcome)
        .animation(reduceMotion ? nil : LivelyBrand.Motion.normal, value: workspace.tab)
        .sheet(isPresented: $workspace.isPresentingAddVideo) {
            AddVideoFlowView(
                spaceMonitor: spaceMonitor,
                configStore: configStore,
                onClose: { workspace.isPresentingAddVideo = false }
            )
        }
        .background {
            Button("Pause or Resume") { wallpaperController.togglePause() }
                .keyboardShortcut("p", modifiers: [.command])
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            Button("Quit Lively") { NSApp.terminate(nil) }
                .keyboardShortcut("q", modifiers: [.command])
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            HStack(spacing: LivelyBrand.Spacing.sm) {
                LivelyAppMark(size: 28)
                Text("Lively")
                    .font(LivelyBrand.Typography.title)
                    .foregroundStyle(LivelyBrand.onSurface)
                    .lineLimit(1)
            }
            .padding(.leading, 74)

            Spacer(minLength: LivelyBrand.Spacing.sm)

            HStack(spacing: LivelyBrand.Spacing.sm) {
                LivelyIconButton(
                    systemImage: "arrow.down.right.and.arrow.up.left",
                    help: "Switch to Menu Bar"
                ) {
                    LibraryWindowController.shared.closeWorkspace()
                }
                LivelyIconButton(
                    systemImage: isPlaying ? "pause" : "play",
                    help: isPlaying ? "Pause wallpapers" : "Resume wallpapers"
                ) {
                    if isPlaying || wallpaperController.isPaused {
                        wallpaperController.togglePause()
                    } else {
                        resumeFromEnergyPause()
                    }
                }
                LivelyPrimaryButton(title: "Add Video", systemImage: "plus") {
                    NotificationCenter.default.post(name: .livelyPresentAddVideo, object: nil)
                }
            }
            .padding(.trailing, LivelyBrand.Spacing.lg)
        }
        .overlay { tabCapsule }
        .frame(height: LivelyBrand.headerHeight)
        .background(LivelyBrand.surfaceContainerLowest)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(height: 1)
        }
    }

    private var tabCapsule: some View {
        HStack(spacing: LivelyBrand.Spacing.xs) {
            segment("Displays", systemImage: "display", tab: .displays)
            segment("Library", systemImage: "photo.on.rectangle", tab: .library)
            segment("Settings", systemImage: "gearshape", tab: .settings)
        }
        .padding(LivelyBrand.Spacing.xs)
        .background(
            Capsule(style: .continuous)
                .fill(LivelyBrand.surfaceContainer)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Main")
    }

    private func segment(_ title: String, systemImage: String, tab: LivelyTab) -> some View {
        let isSelected = workspace.tab == tab
        return Button {
            withAnimation(reduceMotion ? nil : LivelyBrand.Motion.normal) {
                workspace.tab = tab
            }
        } label: {
            HStack(spacing: LivelyBrand.Spacing.xs) {
                PhIcon(systemName: systemImage, size: 16)
                Text(title)
                    .font(LivelyBrand.Typography.labelMd)
            }
            .foregroundStyle(isSelected ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
            .padding(.horizontal, LivelyBrand.Spacing.md)
            .padding(.vertical, 4)
            .background {
                if isSelected {
                    Capsule(style: .continuous)
                        .fill(colorScheme == .dark ? LivelyBrand.surfaceContainerHighest : LivelyBrand.surfaceContainerLowest)
                        .shadow(color: LivelyBrand.onSurface.opacity(0.06), radius: 1, x: 0, y: 1)
                }
            }
        }
        .buttonStyle(PressScaleButtonStyle())
        .focusEffectDisabled()
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Body

    @ViewBuilder
    private var tabBody: some View {
        switch workspace.tab {
        case .displays:
            DisplaysView(spaceMonitor: spaceMonitor, configStore: configStore)
                .transition(.opacity)
        case .library:
            LibraryView(
                spaceMonitor: spaceMonitor,
                configStore: configStore,
                libraryManager: WallpaperLibraryManager.shared
            )
            .transition(.opacity)
        case .settings:
            PreferencesView(
                spaceMonitor: spaceMonitor,
                configStore: configStore,
                section: $workspace.settingsSection,
                onOpenDisplays: {
                    withAnimation(reduceMotion ? nil : LivelyBrand.Motion.normal) {
                        workspace.tab = .displays
                    }
                }
            )
            .transition(.opacity)
        }
    }

    // MARK: - Banners

    private var isEnergyPaused: Bool {
        wallpaperController.isEnergyPauseActive
    }

    private var isPlaying: Bool {
        PlaybackHaltPolicy.reason(
            isPaused: wallpaperController.isPaused,
            isThrottled: wallpaperController.isThrottled,
            isBatteryPaused: wallpaperController.isBatteryPaused,
            isLowPowerMode: wallpaperController.isLowPowerMode,
            isSystemSuspended: wallpaperController.isSystemSuspended,
            ignoresEnergyPolicy: wallpaperController.isBatterySaverOverridden
        ) == nil
    }

    @ViewBuilder
    private var statusBanners: some View {
        if let version = updateChecker.availableVersion, !hideUpdate {
            updateBanner(version: version)
                .transition(LivelyBrand.contentTransition)
        }
        if isEnergyPaused {
            energyBanner
                .transition(LivelyBrand.contentTransition)
        }
    }

    /// Showing the update banner uses the normal curve. Dismissing it uses exit,
    /// including when the remind-later control supplies that transaction itself.
    private var updateBannerAnimation: Animation {
        hideUpdate ? LivelyBrand.Motion.exit : LivelyBrand.Motion.normal
    }

    private func updateBanner(version: String) -> some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            Circle()
                .fill(LivelyBrand.primary)
                .frame(width: LivelyBrand.Spacing.sm, height: LivelyBrand.Spacing.sm)
            Text("Lively \(version) is available")
                .font(LivelyBrand.Typography.labelMd)
                .foregroundStyle(LivelyBrand.onSurface)
                .lineLimit(1)
            Spacer(minLength: LivelyBrand.Spacing.sm)
            LivelyPrimaryButton(title: "Update") {
                updateChecker.openReleasePage()
            }
            LivelyIconButton(systemImage: "xmark", help: "Remind me later") {
                withAnimation(reduceMotion ? nil : LivelyBrand.Motion.exit) {
                    hideUpdate = true
                }
            }
        }
        .padding(.horizontal, LivelyBrand.Spacing.lg)
        .padding(.vertical, LivelyBrand.Spacing.sm)
        .frame(maxWidth: .infinity, minHeight: LivelyBrand.Spacing.controlMin + LivelyBrand.Spacing.sm, alignment: .leading)
        .background(LivelyBrand.surfaceContainerLow)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(height: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("App update available")
    }

    private var energyBanner: some View {
        HStack(alignment: .center, spacing: LivelyBrand.Spacing.md) {
            PhIcon(systemName: wallpaperController.isForcedBatteryPause ? "battery.0percent" : "battery.25percent", size: 16)
                .foregroundStyle(LivelyBrand.tertiary)
                .opacity(batteryPulse ? 0.22 : 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                Text("Paused to save battery")
                    .font(LivelyBrand.Typography.title)
                    .foregroundStyle(LivelyBrand.onSurface)
                Text(energyDetail)
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: LivelyBrand.Spacing.sm)
            LivelySecondaryButton(title: "Adjust Limit") {
                workspace.settingsSection = .playback
                withAnimation(reduceMotion ? nil : LivelyBrand.Motion.normal) {
                    workspace.tab = .settings
                }
            }
            LivelyPrimaryButton(title: "Resume Anyway", systemImage: "play") {
                resumeFromEnergyPause()
            }
        }
        .padding(.horizontal, LivelyBrand.Spacing.lg)
        .padding(.vertical, LivelyBrand.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LivelyBrand.surfaceContainerLow)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(height: 1)
        }
    }

    private var energyDetail: String {
        if wallpaperController.isLowPowerMode && !wallpaperController.isBatteryPaused {
            return "Low Power Mode is on. Resumes when it turns off."
        }
        let threshold = wallpaperController.isForcedBatteryPause
            ? Int(AppPreferences.forcedBatteryPausePercent.rounded())
            : Int(preferences.batteryPauseThreshold.rounded())
        if let level = wallpaperController.batteryLevelPercent {
            let pct = Int(level.rounded())
            return "Battery is at \(pct)%, below your \(threshold)% limit. Resumes automatically when plugged in."
        }
        return "Below your \(threshold)% limit. Resumes automatically when plugged in."
    }

    private func syncBatteryPulse() {
        if reduceMotion || !isEnergyPaused {
            batteryPulse = false
        } else if !batteryPulse {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                batteryPulse = true
            }
        }
    }

    private func resumeFromEnergyPause() {
        wallpaperController.resumeFromBatterySaver()
        AccessibilityNotification.Announcement("Playback resumed.").post()
    }
}
