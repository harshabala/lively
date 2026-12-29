import SwiftUI
import AppKit
import AVFoundation
import UniformTypeIdentifiers

private let supportedVideoTypes: [UTType] = [.mpeg4Movie, .quickTimeMovie, .movie]

// MARK: - Screen Card View

struct ScreenCardView: View {
    let space: ScreenSpace
    let configStore: ConfigStore
    @ObservedObject var spaceMonitor: SpaceMonitor
    /// 1-based index among connected displays (Display 1, Display 2, …).
    var displayIndex: Int = 1
    /// First display receives welcome-sheet “Choose a video…” file picker.
    var isPrimaryDisplay: Bool = false
    /// Empty non-primary stage can copy Display 1 when that display has a wallpaper.
    var canMirrorPrimary: Bool = false
    var onMirrorPrimary: @MainActor () -> Void = {}

    @ObservedObject private var preferences = AppPreferences.shared
    @EnvironmentObject var wallpaperController: WallpaperController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ViewState private var currentConfig: SpaceConfig?
    @ViewState private var isTargetedMain = false
    @ViewState private var isTargetedLight = false
    @ViewState private var isTargetedDark = false
    @ViewState private var isValidatingMain = false
    @ViewState private var isValidatingLight = false
    @ViewState private var isValidatingDark = false
    @ViewState private var resolvedStaticURL: URL?
    @ViewState private var resolvedLightURL: URL?
    @ViewState private var resolvedDarkURL: URL?

    @ViewState private var errorMessage: String?
    @ViewState private var errorClearTask: Task<Void, Swift.Error>?

    /// Sticky success chip (not auto-dismiss) after assign.
    @ViewState private var showPlayingBanner = false
    @ViewState private var showSpacesCoach = false
    @ViewState private var showApplyAllConfirm = false
    @ViewState private var showActionsMenu = false

    private var config: SpaceConfig? { currentConfig }

    private var currentWallpaper: DynamicWallpaper {
        config?.dynamicWallpaper ?? DynamicWallpaper()
    }

    private var activeWallpaperURL: URL? {
        if currentWallpaper.mode == .appearance {
            let isDark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            if isDark { return resolvedDarkURL ?? resolvedLightURL }
            return resolvedLightURL ?? resolvedDarkURL
        }
        return resolvedStaticURL
    }

    private var mediaRateLabel: String? {
        guard let url = activeWallpaperURL else { return nil }
        let library = WallpaperLibraryManager.shared
        let match = library.items.first { library.fileURL(for: $0).path == url.path }
        return match?.media?.rateLabel
    }

    /// "filename · 60 fps" when media facts exist; filename alone otherwise.
    private var wallpaperMeta: String? {
        // Library copies have code-like file names, so show only the frame rate for them.
        guard let wallpaperFileName else { return mediaRateLabel }
        if let mediaRateLabel {
            return "\(wallpaperFileName) · \(mediaRateLabel)"
        }
        return wallpaperFileName
    }

    private var wallpaperFileName: String? {
        let sources = [currentWallpaper.staticURL, currentWallpaper.lightURL, currentWallpaper.darkURL].compactMap { $0 }
        if sources.contains(where: { WallpaperLibraryManager.shared.item(matching: $0) != nil }) { return nil }
        if currentWallpaper.mode == .appearance {
            let names = [resolvedLightURL, resolvedDarkURL].compactMap { $0?.lastPathComponent }
            return names.isEmpty ? nil : names.joined(separator: " · ")
        }
        return resolvedStaticURL?.lastPathComponent ?? currentWallpaper.staticURL?.lastPathComponent
    }

    private var wallpaperTitle: String {
        let source = activeWallpaperURL
            ?? (currentWallpaper.mode == .appearance ? (currentWallpaper.lightURL ?? currentWallpaper.darkURL) : currentWallpaper.staticURL)
        guard let source else { return "No wallpaper assigned" }
        if let item = WallpaperLibraryManager.shared.item(matching: source) { return item.name }
        let stem = source.deletingPathExtension().lastPathComponent
        return stem.replacingOccurrences(of: "_", with: " ")
    }

    private var displaySpec: String {
        let screen = space.screen
        let scale = screen.backingScaleFactor
        let width = Int((screen.frame.width * scale).rounded())
        let height = Int((screen.frame.height * scale).rounded())
        return "\(width) × \(height)"
    }

    private var canApplyToAll: Bool {
        spaceMonitor.screenSpaces.count > 1
            && (currentWallpaper.staticURL != nil || resolvedStaticURL != nil)
    }

    private var showsActionsMenu: Bool {
        config != nil || canApplyToAll || activeWallpaperURL != nil
    }

    private var isLive: Bool {
        activeWallpaperURL != nil
            && !wallpaperController.isPaused
            && !wallpaperController.isBatteryPaused
            && !wallpaperController.isThrottled
            && !wallpaperController.isLowPowerMode
            && !wallpaperController.isSystemSuspended
    }

    private var statusLabel: String {
        if activeWallpaperURL == nil {
            return hasMissingAssignment ? "Missing file" : "Unassigned"
        }
        if wallpaperController.isEnergyPauseActive || wallpaperController.isPaused
            || wallpaperController.isThrottled
            || wallpaperController.isSystemSuspended {
            return "Paused"
        }
        return "Playing"
    }

    private var showsBatteryOverlay: Bool {
        wallpaperController.isEnergyPauseActive && activeWallpaperURL != nil
    }

    @Environment(\.colorScheme) private var colorScheme

    private var isDarkNow: Bool { colorScheme == .dark }

    private var displayIsEmpty: Bool {
        switch currentWallpaper.mode {
        case .staticVideo:
            return resolvedStaticURL == nil && currentWallpaper.staticURL == nil
        case .appearance:
            return resolvedLightURL == nil && resolvedDarkURL == nil
                && currentWallpaper.lightURL == nil && currentWallpaper.darkURL == nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
                displayHeader
                modeTabs
            }

            if hasMissingAssignment && currentWallpaper.mode == .appearance {
                missingFileBanner
                    .transition(LivelyBrand.contentTransition)
            }

            if displayIsEmpty {
                dropZone(
                    title: "",
                    icon: "video",
                    url: nil,
                    isTargeted: currentWallpaper.mode == .appearance ? $isTargetedLight : $isTargetedMain,
                    isValidating: currentWallpaper.mode == .appearance ? $isValidatingLight : $isValidatingMain,
                    showsMirror: canMirrorPrimary,
                    onDrop: { url in
                        acceptWallpaper(url, role: .mainOrLight)
                    },
                    onClear: {
                        clearMainOrLight()
                    },
                    onMirror: onMirrorPrimary
                )
            } else {
                HStack(alignment: .top, spacing: LivelyBrand.Spacing.md) {
                    dropZone(
                        title: currentWallpaper.mode == .appearance ? "Light Appearance" + (isDarkNow ? "" : " \u{00B7} Active Now") : "",
                        icon: currentWallpaper.mode == .appearance ? "sun.max" : "video",
                        url: currentWallpaper.mode == .appearance ? resolvedLightURL : resolvedStaticURL,
                        isTargeted: currentWallpaper.mode == .appearance ? $isTargetedLight : $isTargetedMain,
                        isValidating: currentWallpaper.mode == .appearance ? $isValidatingLight : $isValidatingMain,
                        fileMissing: currentWallpaper.mode == .staticVideo && hasMissingStatic,
                        missingPath: currentWallpaper.staticURL.map { ($0.path as NSString).abbreviatingWithTildeInPath },
                        showsBatteryPause: showsBatteryOverlay && (
                            currentWallpaper.mode == .staticVideo
                                || resolvedLightURL == activeWallpaperURL
                        ),
                        onDrop: { url in
                            acceptWallpaper(url, role: .mainOrLight)
                        },
                        onClear: {
                            clearMainOrLight()
                        }
                    )

                    if currentWallpaper.mode == .appearance {
                        dropZone(
                            title: "Dark Appearance" + (isDarkNow ? " \u{00B7} Active Now" : ""),
                            icon: "moon.stars",
                            url: resolvedDarkURL,
                            isTargeted: $isTargetedDark,
                            isValidating: $isValidatingDark,
                            fileMissing: hasMissingDark,
                            showsBatteryPause: showsBatteryOverlay && resolvedDarkURL == activeWallpaperURL,
                            onDrop: { url in
                                acceptWallpaper(url, role: .dark)
                            },
                            onClear: {
                                clearDark()
                            }
                        )
                        .transition(LivelyBrand.contentTransition)
                    }
                }
            }

            if currentWallpaper.mode == .appearance && !displayIsEmpty {
                Text("Automatically switches when macOS changes Light or Dark appearance.")
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
            }

            if showPlayingBanner {
                stickyPlayingBanner
                    .transition(LivelyBrand.contentTransition)
            }

            if showSpacesCoach {
                spacesCoachBanner
                    .transition(LivelyBrand.contentTransition)
            }

            displaySettingsSection
        }
        .animation(reduceMotion ? nil : LivelyBrand.Motion.fast, value: errorMessage)
        .animation(reduceMotion ? nil : LivelyBrand.Motion.normal, value: currentWallpaper.mode)
        .animation(reduceMotion ? nil : LivelyBrand.Motion.normal, value: config != nil)
        .animation(reduceMotion ? nil : LivelyBrand.Motion.normal, value: showsBatteryOverlay)
        .overlay(alignment: .top) {
            if let error = errorMessage {
                Text(error)
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onErrorContainer)
                    .padding(.horizontal, LivelyBrand.Spacing.md)
                    .padding(.vertical, LivelyBrand.Spacing.sm)
                    .background(LivelyBrand.errorContainer, in: RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
                    .padding(.top, LivelyBrand.Spacing.sm)
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .onReceive(wallpaperController.playbackErrors) { (targetSpaceKey, message) in
            if targetSpaceKey == space.spaceKey {
                showPlayingBanner = false
                showError("Playback failed: \(message)")
            }
        }
        .onAppear {
            currentConfig = configStore.configs[space.spaceKey]
            refreshResolvedURLs()
        }
        .onReceive(configStore.$configs) { newConfigs in
            let newConfig = newConfigs[space.spaceKey]
            if currentConfig?.dynamicWallpaper != newConfig?.dynamicWallpaper
                || (currentConfig == nil && newConfig != nil)
                || (currentConfig != nil && newConfig == nil) {
                currentConfig = newConfig
                refreshResolvedURLs()
                if newConfig == nil {
                    showPlayingBanner = false
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .livelyRequestFirstVideoPick)) { _ in
            guard isPrimaryDisplay else { return }
            openFilePicker(isValidating: $isValidatingMain) { url in
                acceptWallpaper(url, role: .mainOrLight)
            }
        }

        .confirmationDialog(
            "Apply this wallpaper to every connected display?",
            isPresented: $showApplyAllConfirm,
            titleVisibility: .visible
        ) {
            Button("Apply to All Displays") {
                applyToAllDisplays()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: - Missing file / sticky banners

    private var hasMissingStatic: Bool {
        currentWallpaper.mode == .staticVideo
            && currentWallpaper.staticURL != nil
            && resolvedStaticURL == nil
            && config != nil
    }

    private var hasMissingLight: Bool {
        currentWallpaper.mode == .appearance
            && currentWallpaper.lightURL != nil
            && resolvedLightURL == nil
    }

    private var hasMissingDark: Bool {
        currentWallpaper.mode == .appearance
            && currentWallpaper.darkURL != nil
            && resolvedDarkURL == nil
    }

    private var hasMissingAssignment: Bool {
        hasMissingStatic || hasMissingLight || hasMissingDark
    }

    private var missingFileBanner: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            PhIcon(systemName: "exclamationmark.triangle", size: 16)
                .foregroundStyle(LivelyBrand.tertiary)
            VStack(alignment: .leading, spacing: 2) {
                Text("File missing")
                    .font(LivelyBrand.Typography.label)
                    .foregroundStyle(LivelyBrand.onSurface)
                Text("The video was moved or deleted. Reselect it to restore this wallpaper.")
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button("Reselect") {
                let binding = hasMissingDark && !hasMissingStatic && !hasMissingLight
                    ? $isValidatingDark
                    : (hasMissingLight ? $isValidatingLight : $isValidatingMain)
                openFilePicker(isValidating: binding) { url in
                    if hasMissingDark && currentWallpaper.mode == .appearance && resolvedDarkURL == nil
                        && currentWallpaper.darkURL != nil && resolvedLightURL != nil {
                        acceptWallpaper(url, role: .dark)
                    } else {
                        acceptWallpaper(url, role: .mainOrLight)
                    }
                }
            }
            .buttonStyle(PressScaleButtonStyle())
            .font(LivelyBrand.Typography.labelMd)
            .foregroundStyle(LivelyBrand.onSurface)
            .padding(.horizontal, LivelyBrand.Spacing.md)
            .frame(minHeight: LivelyBrand.Spacing.controlMin)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                    .fill(LivelyBrand.surfaceContainerLow)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                    .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
            )
            .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
        }
        .padding(LivelyBrand.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                .fill(LivelyBrand.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    private var stickyPlayingBanner: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            PhIcon(systemName: "checkmark.circle", size: 16)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
            VStack(alignment: .leading, spacing: 2) {
                Text("Playing on this display")
                    .font(LivelyBrand.Typography.label)
                    .foregroundStyle(LivelyBrand.onSurface)
                if preferences.playbackQuality == .high {
                    Text("If your Mac gets warm, try Power Saver under Settings → Playback.")
                        .font(LivelyBrand.Typography.bodySm)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            Button {
                showPlayingBanner = false
            } label: {
                PhIcon(systemName: "xmark", size: 16)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .frame(width: LivelyBrand.Spacing.controlMin, height: LivelyBrand.Spacing.controlMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Dismiss playing status")
        }
        .padding(LivelyBrand.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                .fill(LivelyBrand.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    private var spacesCoachBanner: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            PhIcon(systemName: "rectangle.on.rectangle", size: 16)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
            Text("Switch Spaces (Control + ←/→) to set a different wallpaper on another desktop.")
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurface)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Got It") {
                showSpacesCoach = false
                preferences.hasSeenSpacesCoach = true
            }
            .font(LivelyBrand.Typography.labelMd)
            .foregroundStyle(LivelyBrand.onSurface)
            .buttonStyle(PressScaleButtonStyle())
            .frame(minHeight: LivelyBrand.Spacing.controlMin)
            .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
        }
        .padding(LivelyBrand.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                .fill(LivelyBrand.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    // MARK: Header

    private var modeTabs: some View {
        HStack(spacing: LivelyBrand.Spacing.lg) {
            modeTab("Single Video", mode: .staticVideo)
            modeTab("Light & Dark", mode: .appearance)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .bottom) {
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(height: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Playback Mode")
    }

    private func modeTab(_ title: String, mode: DynamicMode) -> some View {
        let selected = currentWallpaper.mode == mode
        return Button {
            var updated = currentWallpaper
            updated.mode = mode
            configStore.assign(dynamicWallpaper: updated, toSpaceKey: space.spaceKey)
        } label: {
            Text(title)
                .font(LivelyBrand.Typography.labelMd)
                .foregroundStyle(selected ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
                .padding(.bottom, LivelyBrand.Spacing.sm)
                .frame(minHeight: LivelyBrand.Spacing.controlMin, alignment: .bottom)
        }
        .buttonStyle(PressScaleButtonStyle())
        .focusEffectDisabled()
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var displayHeader: some View {
        HStack(alignment: .top, spacing: LivelyBrand.Spacing.md) {
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                HStack(alignment: .firstTextBaseline, spacing: LivelyBrand.Spacing.md) {
                    Text("Display \(displayIndex) · \(space.displayName)")
                        .font(LivelyBrand.Typography.headlineMd)
                        .foregroundStyle(LivelyBrand.onSurface)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    HStack(spacing: LivelyBrand.Spacing.xs) {
                        Circle()
                            .fill(isLive ? LivelyBrand.primary : LivelyBrand.outlineVariant)
                            .frame(width: 8, height: 8)
                        Text(statusLabel)
                            .font(LivelyBrand.Typography.labelSm)
                            .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(statusLabel)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Display \(displayIndex), \(space.displayName), \(statusLabel)")

                Text(displaySpec)
                    .font(LivelyBrand.Typography.mono)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
            }

            Spacer(minLength: LivelyBrand.Spacing.sm)

            if showsActionsMenu {
                actionsMenuButton
            }
        }
    }

    private var actionsMenuButton: some View {
        Button {
            showActionsMenu.toggle()
        } label: {
            PhIcon(systemName: "ellipsis", size: 18)
                .foregroundStyle(showActionsMenu ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
                .frame(width: LivelyBrand.Spacing.controlMin, height: LivelyBrand.Spacing.controlMin)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .fill(showActionsMenu ? LivelyBrand.surfaceContainerHigh : LivelyBrand.surfaceContainerLow)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .strokeBorder(showActionsMenu ? LivelyBrand.outline : LivelyBrand.outlineVariant, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
        }
        .buttonStyle(PressScaleButtonStyle())
        .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
        .accessibilityLabel("Display actions")
        .popover(isPresented: $showActionsMenu, arrowEdge: .bottom) {
            actionsMenu
        }
    }

    private var actionsMenu: some View {
        LivelyMenuSurface {
            if canApplyToAll {
                LivelyMenuRow(title: "Apply to All Displays", systemImage: "display") {
                    showActionsMenu = false
                    showApplyAllConfirm = true
                }
            }
            if activeWallpaperURL != nil {
                LivelyMenuRow(title: "Reveal in Finder", systemImage: "folder") {
                    showActionsMenu = false
                    revealInFinder()
                }
            }
            if config != nil {
                LivelyMenuRow(
                    title: currentWallpaper.isMuted ? "Unmute" : "Mute",
                    systemImage: currentWallpaper.isMuted ? "speaker.wave.2" : "speaker.slash"
                ) {
                    showActionsMenu = false
                    setMuted(!currentWallpaper.isMuted)
                }
            }
            if canApplyToAll || activeWallpaperURL != nil || config != nil {
                Rectangle()
                    .fill(LivelyBrand.outlineVariant)
                    .frame(height: 1)
                    .padding(.vertical, LivelyBrand.Spacing.xs)
            }
            if config != nil {
                LivelyMenuRow(title: "Remove Wallpaper", systemImage: "trash", isDestructive: true) {
                    showActionsMenu = false
                    confirmRemoveWallpaper()
                }
            }
        }
    }

    // MARK: - Display Settings

    private var footerTitle: String {
        if activeWallpaperURL == nil && !hasMissingAssignment {
            return "Unassigned"
        }
        return wallpaperTitle
    }

    private var footerMeta: String {
        if activeWallpaperURL == nil && !hasMissingAssignment {
            return "Select a loop from Quick Assign"
        }
        return wallpaperMeta ?? ""
    }

    private var displaySettingsSection: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: LivelyBrand.Spacing.lg) {
                    wallpaperIdentity
                    Spacer(minLength: LivelyBrand.Spacing.sm)
                    if config != nil {
                        controlsCluster
                    }
                }
                VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
                    wallpaperIdentity
                    if config != nil {
                        controlsCluster
                    }
                }
            }
        }
        .padding(.top, LivelyBrand.Spacing.md)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(height: 1)
        }
    }

    private var wallpaperIdentity: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(footerTitle)
                .font(LivelyBrand.Typography.title)
                .foregroundStyle(LivelyBrand.onSurface)
                .lineLimit(1)
                .truncationMode(.middle)
            if !footerMeta.isEmpty {
                Text(footerMeta)
                    .font(LivelyBrand.Typography.mono)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var controlsCluster: some View {
        HStack(spacing: LivelyBrand.Spacing.lg) {
            scaleControl
            muteControl
            if !currentWallpaper.isMuted {
                Slider(
                    value: Binding(
                        get: { currentWallpaper.volume },
                        set: { newValue in
                            updateSettings(
                                gravity: currentWallpaper.videoGravity,
                                isMuted: false,
                                volume: newValue
                            )
                        }
                    ),
                    in: 0...1
                )
                .tint(LivelyBrand.onSurface)
                .controlSize(.small)
                .frame(width: 100)
                .frame(minHeight: LivelyBrand.Spacing.controlMin)
                .accessibilityLabel("Volume")
                .accessibilityValue("\(Int(currentWallpaper.volume * 100)) percent")
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : LivelyBrand.Motion.fast, value: currentWallpaper.isMuted)
    }

    private var scaleControl: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            Text("Scale")
                .font(LivelyBrand.Typography.labelSm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .accessibilityHidden(true)

            HStack(spacing: 2) {
                scalePill("Fill", gravity: .fill)
                scalePill("Fit", gravity: .fit)
                scalePill("Stretch", gravity: .stretch)
            }
            .padding(2)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                    .fill(LivelyBrand.surfaceContainer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                    .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
            )
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Scale")
        }
    }

    private func scalePill(_ title: String, gravity: VideoGravity) -> some View {
        let selected = currentWallpaper.videoGravity == gravity
        return Button {
            updateSettings(gravity: gravity, isMuted: currentWallpaper.isMuted, volume: currentWallpaper.volume)
        } label: {
            Text(title)
                .font(LivelyBrand.Typography.labelSm)
                .foregroundStyle(selected ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
                .padding(.horizontal, LivelyBrand.Spacing.md)
                .frame(minWidth: LivelyBrand.Spacing.controlMin, minHeight: LivelyBrand.Spacing.controlMin)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .fill(selected ? LivelyBrand.surfaceContainerLowest : Color.clear)
                )
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var muteControl: some View {
        Button {
            setMuted(!currentWallpaper.isMuted)
        } label: {
            HStack(spacing: LivelyBrand.Spacing.sm) {
                PhIcon(systemName: currentWallpaper.isMuted ? "speaker.slash" : "speaker.wave.2", size: 16)
                Text(currentWallpaper.isMuted ? "Muted" : "Sound On")
                    .font(LivelyBrand.Typography.labelSm)
                muteSwitch
            }
            .foregroundStyle(LivelyBrand.onSurfaceVariant)
            .frame(minHeight: LivelyBrand.Spacing.controlMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(currentWallpaper.isMuted ? "Muted" : "Sound on")
        .accessibilityValue(currentWallpaper.isMuted ? "On" : "Off")
        .accessibilityAddTraits(.isButton)
    }

    private var muteSwitch: some View {
        let muted = currentWallpaper.isMuted
        return Capsule()
            .fill(muted ? LivelyBrand.primary : LivelyBrand.surfaceContainerHighest)
            .overlay {
                if !muted {
                    Capsule()
                        .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                }
            }
            .frame(width: 40, height: 24)
            .overlay(alignment: muted ? .trailing : .leading) {
                Circle()
                    .fill(LivelyBrand.onPrimary)
                    .padding(4)
                    .frame(width: 24, height: 24)
            }
            .animation(reduceMotion ? nil : LivelyBrand.Motion.fast, value: muted)
            .accessibilityHidden(true)
    }

    // MARK: Drop Zone

    private func refreshResolvedURLs() {
        resolvedStaticURL = configStore.resolveBookmark(for: space.spaceKey, bookmarkKey: "static")
        resolvedLightURL = configStore.resolveBookmark(for: space.spaceKey, bookmarkKey: "light")
        resolvedDarkURL = configStore.resolveBookmark(for: space.spaceKey, bookmarkKey: "dark")
    }

    private func dropZone(
        title: String,
        icon: String,
        url: URL?,
        isTargeted: Binding<Bool>,
        isValidating: Binding<Bool>,
        fileMissing: Bool = false,
        missingPath: String? = nil,
        showsBatteryPause: Bool = false,
        showsMirror: Bool = false,
        onDrop: @escaping @MainActor (URL) -> Void,
        onClear: @escaping @MainActor () -> Void,
        onMirror: @escaping @MainActor () -> Void = {}
    ) -> some View {
        DropZoneView(
            title: title,
            icon: icon,
            url: url,
            isTargeted: isTargeted,
            isValidating: isValidating,
            fileMissing: fileMissing,
            missingPath: missingPath,
            reduceMotion: reduceMotion,
            batteryMessage: showsBatteryPause ? batteryPauseMessage : nil,
            batteryPercent: wallpaperController.batteryLevelPercent ?? 0,
            showsMirror: showsMirror,
            onFilePick: { openFilePicker(isValidating: isValidating, onPick: onDrop) },
            onURLDrop: { dropped in
                handleURLSelection(dropped, isValidating: isValidating, onAccept: onDrop)
            },
            onError: { message in
                showError(message)
            },
            onClear: onClear,
            onAdjustLimit: adjustBatteryLimit,
            onResumeAnyway: resumeAnyway,
            onMirror: onMirror
        )
    }

    private var batteryPauseMessage: String {
        let percent = wallpaperController.batteryLevelPercent.map { "\(Int($0.rounded()))%" } ?? "a low level"
        if wallpaperController.isForcedBatteryPause {
            let floor = Int(AppPreferences.forcedBatteryPausePercent)
            return "Battery is at \(percent), below the \(floor)% limit. Resumes automatically when plugged in."
        }
        let threshold = Int(preferences.batteryPauseThreshold.rounded())
        return "Battery is at \(percent), below your \(threshold)% limit. Resumes automatically when plugged in."
    }

    // MARK: - Interactions

    private enum WallpaperRole {
        case mainOrLight
        case dark
    }

    private func updateSettings(gravity: VideoGravity, isMuted: Bool, volume: Float) {
        configStore.updateDisplaySettings(
            for: space.spaceKey,
            gravity: gravity,
            isMuted: isMuted,
            volume: volume
        )
    }

    private func setMuted(_ muted: Bool) {
        updateSettings(
            gravity: currentWallpaper.videoGravity,
            isMuted: muted,
            volume: muted ? 0 : currentWallpaper.volume
        )
    }

    private func adjustBatteryLimit() {
        NotificationCenter.default.post(
            name: .livelyOpenWorkspace,
            object: nil,
            userInfo: ["tab": "settings"]
        )
    }

    private func resumeAnyway() {
        wallpaperController.resumeFromBatterySaver()
    }

    private func revealInFinder() {
        guard let url = activeWallpaperURL else { return }
        let accessing = url.startAccessingSecurityScopedResource()
        NSWorkspace.shared.activateFileViewerSelecting([url])
        if accessing {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                url.stopAccessingSecurityScopedResource()
            }
        }
    }

    private func acceptWallpaper(_ url: URL, role: WallpaperRole) {
        let wasFirstTime = !AppMetrics.shared.isActivated
        var updated = currentWallpaper
        switch role {
        case .mainOrLight:
            if updated.mode == .appearance {
                updated.lightURL = url
            } else {
                updated.staticURL = url
            }
        case .dark:
            updated.darkURL = url
        }
        configStore.assign(dynamicWallpaper: updated, toSpaceKey: space.spaceKey)
        showPlayingBanner = true
        AccessibilityNotification.Announcement("Playing on this display.").post()
        if wasFirstTime || !preferences.hasSeenSpacesCoach {
            showSpacesCoach = true
        }
    }

    private func clearMainOrLight() {
        var updated = currentWallpaper
        if updated.mode == .appearance {
            updated.lightURL = nil
            if updated.darkURL == nil {
                configStore.remove(spaceKey: space.spaceKey)
            } else {
                configStore.assign(dynamicWallpaper: updated, toSpaceKey: space.spaceKey)
            }
        } else {
            configStore.remove(spaceKey: space.spaceKey)
        }
        showPlayingBanner = false
    }

    private func clearDark() {
        var updated = currentWallpaper
        updated.darkURL = nil
        if updated.lightURL == nil {
            configStore.remove(spaceKey: space.spaceKey)
        } else {
            configStore.assign(dynamicWallpaper: updated, toSpaceKey: space.spaceKey)
        }
    }

    private func applyToAllDisplays() {
        let url = resolvedStaticURL ?? currentWallpaper.staticURL
        guard let url else { return }
        let keys = spaceMonitor.screenSpaces.map(\.spaceKey)
        configStore.applyStaticWallpaper(url, toAllSpaceKeys: keys)
        showPlayingBanner = true
        AccessibilityNotification.Announcement("Wallpaper applied to all displays.").post()
    }

    private func showError(_ message: String) {
        errorMessage = message
        AccessibilityNotification.Announcement(message).post()
        errorClearTask?.cancel()
        errorClearTask = Task { @MainActor in
            do {
                try await Task.sleep(for: .seconds(5))
                errorMessage = nil
            } catch {
                // Task was cancelled — do not update state
            }
        }
    }

    private func handleURLSelection(
        _ url: URL,
        isValidating: Binding<Bool>,
        onAccept: @escaping @MainActor (URL) -> Void
    ) {
        Task { @MainActor in
            isValidating.wrappedValue = true
            defer { isValidating.wrappedValue = false }

            switch await VideoValidator.validate(url) {
            case .invalid(let message):
                showError(message)
            case .valid:
                errorMessage = nil
                onAccept(url)
            }
        }
    }

    @MainActor
    private func confirmRemoveWallpaper() {
        let alert = NSAlert()
        alert.messageText = "Remove wallpaper?"
        alert.informativeText = "This removes the assigned video configuration from this Space."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Remove")
        alert.addButton(withTitle: "Cancel")

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            configStore.remove(spaceKey: space.spaceKey)
        }
    }

    @MainActor
    private func openFilePicker(
        isValidating: Binding<Bool>,
        onPick: @escaping @MainActor (URL) -> Void
    ) {
        NSApp.activate()

        let panel = NSOpenPanel()
        panel.allowedContentTypes = supportedVideoTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Choose a video wallpaper"
        panel.prompt = "Select"

        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                self.handleURLSelection(url, isValidating: isValidating, onAccept: onPick)
            }
        }
    }
}

// MARK: - Drop Zone View

/// Self-contained drop zone so each preview owns its own drop-target state.
private struct DropZoneView: View {
    let title: String
    let icon: String
    let url: URL?
    let isTargeted: Binding<Bool>
    let isValidating: Binding<Bool>
    let fileMissing: Bool
    let missingPath: String?
    let reduceMotion: Bool
    let batteryMessage: String?
    let batteryPercent: Double
    let showsMirror: Bool
    let onFilePick: @MainActor () -> Void
    let onURLDrop: @MainActor (URL) -> Void
    let onError: @MainActor (String) -> Void
    let onClear: @MainActor () -> Void
    let onAdjustLimit: @MainActor () -> Void
    let onResumeAnyway: @MainActor () -> Void
    let onMirror: @MainActor () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
            if !title.isEmpty {
                Text(title)
                    .font(LivelyBrand.Typography.labelMd)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
            }

            preview

            if !title.isEmpty, let url {
                HStack(spacing: LivelyBrand.Spacing.sm) {
                    Text(url.lastPathComponent)
                        .font(LivelyBrand.Typography.mono)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: LivelyBrand.Spacing.xs)
                    LivelySecondaryButton(title: "Change") { onFilePick() }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel(
            url.map { "\(title.isEmpty ? "Wallpaper" : title), \($0.lastPathComponent)" }
                ?? "\(title.isEmpty ? "Wallpaper" : title), choose video"
        )
        .accessibilityHint(url == nil ? "Drag and drop a video, or click Choose Video" : "Click to change video, or use Remove Wallpaper in the actions menu")
        .onDrop(of: [.fileURL], isTargeted: isTargeted) { providers in
            guard let provider = providers.first else { return false }
            provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, error in
                if let error = error {
                    Task { @MainActor in
                        onError(error.localizedDescription)
                    }
                    return
                }
                guard
                    let data = item as? Data,
                    let url = URL(dataRepresentation: data, relativeTo: nil)
                else {
                    Task { @MainActor in
                        onError("Failed to parse dropped file.")
                    }
                    return
                }
                Task { @MainActor in onURLDrop(url) }
            }
            return true
        }
    }

    private var preview: some View {
        Color.clear
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay {
                if isValidating.wrappedValue {
                    progressView
                } else if let url = url {
                    activeVideoView(url: url)
                } else if fileMissing {
                    missingPlaceholderView
                } else {
                    emptyPlaceholderView
                }
            }
            .overlay {
                if let batteryMessage, url != nil, !isValidating.wrappedValue {
                    BatteryPauseCard(
                        percent: batteryPercent,
                        message: batteryMessage,
                        reduceMotion: reduceMotion,
                        onAdjustLimit: onAdjustLimit,
                        onResumeAnyway: onResumeAnyway
                    )
                    .padding(LivelyBrand.Spacing.lg)
                }
            }
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .fill(
                    isTargeted.wrappedValue
                        ? LivelyBrand.surfaceContainerHigh
                        : (url == nil ? LivelyBrand.surfaceContainerLow : LivelyBrand.surfaceContainer)
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(
                    isTargeted.wrappedValue || (url == nil && !isValidating.wrappedValue)
                        ? LivelyBrand.outline
                        : LivelyBrand.outlineVariant,
                    style: StrokeStyle(lineWidth: 1, dash: url == nil && !isValidating.wrappedValue ? [6, 4] : [])
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
        .animation(reduceMotion ? nil : LivelyBrand.Motion.fast, value: isTargeted.wrappedValue)
    }

    private var progressView: some View {
        ProgressView()
            .controlSize(.small)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func activeVideoView(url: URL) -> some View {
        ZStack(alignment: .topTrailing) {
            Button {
                onFilePick()
            } label: {
                VideoThumbnailView(url: url, height: 1000, cornerRadius: 0, showLabels: false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .colorMultiply(batteryMessage == nil ? Color.white : Color(white: 0.75))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Change video for \(title.isEmpty ? "Wallpaper" : title)")
            .accessibilityHint("Opens the file picker")

            if batteryMessage == nil {
                Button {
                    onClear()
                } label: {
                    PhIcon(systemName: "xmark", size: 16)
                        .foregroundStyle(LivelyBrand.onSurface)
                        .frame(width: LivelyBrand.Spacing.controlMin, height: LivelyBrand.Spacing.controlMin)
                        .background(LivelyBrand.surfaceContainerLowest, in: RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
                        .overlay(
                            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                        )
                }
                .buttonStyle(PressScaleButtonStyle())
                .padding(LivelyBrand.Spacing.sm)
                .help("Clear this video")
                .accessibilityLabel("Remove video")
            }
        }
    }

    private var missingPlaceholderView: some View {
        VStack(spacing: LivelyBrand.Spacing.sm) {
            PhIcon(systemName: "exclamationmark.triangle", size: 20)
                .foregroundStyle(LivelyBrand.error)
            Text("Video file not found")
                .font(LivelyBrand.Typography.title)
                .foregroundStyle(LivelyBrand.onSurface)
            if let missingPath {
                Text(missingPath)
                    .font(LivelyBrand.Typography.mono)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Text("This file was moved, renamed, or deleted from disk.")
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .multilineTextAlignment(.center)
            HStack(spacing: LivelyBrand.Spacing.sm) {
                LivelyPrimaryButton(title: "Locate File\u{2026}") { onFilePick() }
                LivelySecondaryButton(title: "Remove Wallpaper") { onClear() }
            }
        }
        .padding(LivelyBrand.Spacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var isStageEmpty: Bool { title.isEmpty }

    private var emptyPlaceholderView: some View {
        VStack(spacing: LivelyBrand.Spacing.md) {
            VStack(spacing: LivelyBrand.Spacing.md) {
                PhIcon(
                    systemName: isTargeted.wrappedValue ? "arrow.down.circle" : (isStageEmpty ? "video" : icon),
                    size: isStageEmpty ? 32 : 16
                )
                .foregroundStyle(LivelyBrand.onSurfaceVariant)

                if isTargeted.wrappedValue {
                    Text("Drop here")
                        .font(LivelyBrand.Typography.title)
                        .foregroundStyle(LivelyBrand.onSurface)
                } else if isStageEmpty {
                    VStack(spacing: LivelyBrand.Spacing.xs) {
                        Text("No wallpaper assigned")
                            .font(LivelyBrand.Typography.title)
                            .foregroundStyle(LivelyBrand.onSurface)
                        Text("Pick a loop from Quick Assign on the right, or mirror Display 1.")
                            .font(LivelyBrand.Typography.bodySm)
                            .foregroundStyle(LivelyBrand.onSurfaceVariant)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 360)
                    }
                } else {
                    Text(title)
                        .font(LivelyBrand.Typography.title)
                        .foregroundStyle(LivelyBrand.onSurface)
                    Text("Drop a video here, or choose a file.")
                        .font(LivelyBrand.Typography.bodySm)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                        .multilineTextAlignment(.center)
                    Text("Choose Video")
                        .font(LivelyBrand.Typography.labelMd)
                        .foregroundStyle(LivelyBrand.onSurface)
                        .padding(.horizontal, LivelyBrand.Spacing.md)
                        .frame(minHeight: LivelyBrand.Spacing.controlMin)
                        .background(
                            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                                .fill(LivelyBrand.surfaceContainerLowest)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                        )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture(perform: onFilePick)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(isStageEmpty ? "No wallpaper assigned" : title)
            .accessibilityHint("Opens the file picker")
            .accessibilityAction(named: "Choose Video", onFilePick)

            if showsMirror && !isTargeted.wrappedValue {
                LivelySecondaryButton(title: "Mirror Display 1", systemImage: "square.on.square", action: onMirror)
            }
        }
        .padding(LivelyBrand.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct BatteryPauseCard: View {
    let percent: Double
    let message: String
    let reduceMotion: Bool
    let onAdjustLimit: () -> Void
    let onResumeAnyway: () -> Void

    var body: some View {
        VStack(spacing: LivelyBrand.Spacing.md) {
            DrainingBattery(percent: percent, width: 54)

            VStack(spacing: LivelyBrand.Spacing.xs) {
                Text("Paused to save battery")
                    .font(LivelyBrand.Typography.title)
                    .foregroundStyle(LivelyBrand.onSurface)
                Text(message)
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: LivelyBrand.Spacing.sm) {
                LivelySecondaryButton(title: "Adjust Limit", action: onAdjustLimit)
                LivelyPrimaryButton(title: "Resume Anyway", systemImage: "play.fill", action: onResumeAnyway)
            }
        }
        .padding(LivelyBrand.Spacing.lg)
        .frame(maxWidth: 360)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.xl)
                .fill(LivelyBrand.surfaceContainerLowest)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.xl)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
    }
}
