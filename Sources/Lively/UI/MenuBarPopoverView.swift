import AppKit
import SwiftUI

/// Menu-bar quick switcher. 400pt wide. The system draws the menu bar; this view does not.
public struct MenuBarPopoverView: View {
    @ObservedObject public var spaceMonitor: SpaceMonitor
    public let configStore: ConfigStore
    @EnvironmentObject var wallpaperController: WallpaperController
    @ObservedObject private var library = WallpaperLibraryManager.shared
    @ObservedObject private var preferences = AppPreferences.shared
    @ObservedObject private var updateChecker = UpdateChecker.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @ViewState private var showMore = false
    @ViewState private var hideUpdate = false
    @ViewState private var previewURL: URL?
    @ViewState private var breathe = false
    @ViewState private var batteryPulse = false

    public init(spaceMonitor: SpaceMonitor, configStore: ConfigStore) {
        self.spaceMonitor = spaceMonitor
        self.configStore = configStore
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            statusRow
            if showsUpdate {
                updateStrip
            }
            previewCard
            quickSwitch
            expandRow
        }
        .padding(LivelyBrand.Spacing.lg)
        .overlay {
            if showMore {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { dismissMoreMenu() }
                    .accessibilityLabel("Dismiss menu")
                    .transition(.identity)
            }
        }
        .overlay(alignment: .topTrailing) {
            if showMore {
                moreMenu
                    .padding(.top, LivelyBrand.Spacing.lg + LivelyBrand.Spacing.controlMin + LivelyBrand.Spacing.xs)
                    .padding(.trailing, LivelyBrand.Spacing.lg)
                    .transition(
                        .asymmetric(
                            insertion: .opacity.combined(with: .offset(y: -4)),
                            removal: .opacity.combined(with: .offset(y: -2))
                        )
                    )
            }
        }
        .frame(width: LivelyBrand.popoverWidth)
        .fixedSize(horizontal: true, vertical: true)
        .background(LivelyBrand.surfaceContainerLowest)
        .preferredColorScheme(preferences.appearance.colorScheme)
        .onAppear {
            refreshPreviewURL()
            syncMotion()
        }
        .onChange(of: activeSpace?.spaceKey) { _, _ in refreshPreviewURL() }
        .onChange(of: wallpaperIdentity) { _, _ in refreshPreviewURL() }
        .onChange(of: colorScheme) { _, _ in refreshPreviewURL() }
        .onChange(of: isPlaying) { _, _ in syncMotion() }
        .onChange(of: reduceMotion) { _, _ in syncMotion() }
        .onChange(of: isEnergyPaused) { _, _ in syncMotion() }
        .onChange(of: updateChecker.availableVersion) { _, _ in hideUpdate = false }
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

    // MARK: - Status

    private var statusRow: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            LivelyAppMark(size: 28, showsStars: true)
            statusMark
            Text(statusLabel)
                .font(LivelyBrand.Typography.label)
                .foregroundStyle(isEnergyPaused ? LivelyBrand.tertiary : LivelyBrand.onSurface)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: LivelyBrand.Spacing.xs)
            HStack(spacing: LivelyBrand.Spacing.xs) {
                LivelyIconButton(
                    systemImage: isPlaying ? "pause" : "play",
                    help: isPlaying ? "Pause playback" : "Resume playback"
                ) {
                    wallpaperController.togglePause()
                }
                LivelyIconButton(
                    systemImage: "arrow.up.left.and.arrow.down.right",
                    help: "Expand App"
                ) {
                    openWorkspace(.displays)
                }
                LivelyIconButton(systemImage: "gearshape", help: "Settings") {
                    openWorkspace(.settings)
                }
                LivelyIconButton(
                    systemImage: "ellipsis",
                    help: "More actions",
                    isActive: showMore
                ) {
                    withAnimation(reduceMotion ? nil : (showMore ? LivelyBrand.Motion.exit : LivelyBrand.Motion.fast)) {
                        showMore.toggle()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var statusMark: some View {
        if isEnergyPaused {
            PhIcon(systemName: wallpaperController.isForcedBatteryPause ? "battery.0percent" : "battery.25percent", size: 16)
                .foregroundStyle(LivelyBrand.tertiary)
                .opacity(batteryPulse ? 0.22 : 1)
                .accessibilityHidden(true)
        } else {
            Circle()
                .fill(isPlaying ? LivelyBrand.primary : LivelyBrand.onSurfaceVariant)
                .frame(width: LivelyBrand.Spacing.sm, height: LivelyBrand.Spacing.sm)
                .accessibilityHidden(true)
        }
    }

    private var statusLabel: String {
        let name = activeSpace?.displayName ?? "this display"
        if isEnergyPaused {
            if let level = wallpaperController.batteryLevelPercent {
                return "Paused · \(Int(level.rounded()))% Battery"
            }
            if wallpaperController.isLowPowerMode {
                return "Paused · Low Power"
            }
            return "Paused · Battery"
        }
        if isPlaying {
            return "Playing on \(name)"
        }
        return "Paused on \(name)"
    }

    // MARK: - Update

    private var showsUpdate: Bool {
        updateChecker.availableVersion != nil && !hideUpdate
    }

    private var updateStrip: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            Circle()
                .fill(LivelyBrand.primary)
                .frame(width: LivelyBrand.Spacing.sm, height: LivelyBrand.Spacing.sm)
            Text("Lively \(updateChecker.availableVersion ?? "") available")
                .font(LivelyBrand.Typography.labelMd)
                .foregroundStyle(LivelyBrand.onSurface)
                .lineLimit(1)
            Spacer(minLength: LivelyBrand.Spacing.xs)
            LivelyPrimaryButton(title: "Update") {
                updateChecker.openReleasePage()
            }
            LivelyIconButton(systemImage: "xmark", help: "Remind me later") {
                hideUpdate = true
            }
        }
        .padding(LivelyBrand.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .fill(LivelyBrand.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("App update available")
    }

    // MARK: - Preview

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
            ZStack {
                previewMedia
                if isEnergyPaused {
                    LivelyBrand.overlayBackground
                    energyCard
                        .padding(LivelyBrand.Spacing.md)
                } else if isPlaying {
                    liveBadge
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                        .padding(LivelyBrand.Spacing.sm)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.md, style: .continuous))

            HStack(alignment: .center, spacing: LivelyBrand.Spacing.sm) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(previewTitle)
                        .font(LivelyBrand.Typography.title)
                        .foregroundStyle(LivelyBrand.onSurface)
                        .lineLimit(1)
                    if let fileName = previewFileName {
                        Text(fileName)
                            .font(LivelyBrand.Typography.mono)
                            .foregroundStyle(LivelyBrand.onSurfaceVariant)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                Spacer(minLength: LivelyBrand.Spacing.sm)
                if currentWallpaper != nil {
                    scaleMenu
                }
            }
        }
        .padding(LivelyBrand.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .fill(LivelyBrand.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var previewMedia: some View {
        Color.clear
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .overlay {
                if let url = previewURL {
                    GeometryReader { geo in
                        VideoThumbnailView(
                            url: url,
                            height: geo.size.height,
                            cornerRadius: 0,
                            showLabels: false
                        )
                        .scaleEffect((!reduceMotion && isPlaying && breathe) ? 1.03 : 1)
                    }
                } else {
                    LivelyBrand.surfaceContainer
                        .overlay {
                            PhIcon(systemName: "film", size: 16)
                                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                        }
                }
            }
            .clipped()
    }

    private var liveBadge: some View {
        HStack(spacing: LivelyBrand.Spacing.xs) {
            Circle()
                .fill(LivelyBrand.primary)
                .frame(width: 6, height: 6)
            Text("LIVE")
                .font(LivelyBrand.Typography.mono)
        }
        .foregroundStyle(LivelyBrand.inverseOnSurface)
        .padding(.horizontal, LivelyBrand.Spacing.sm)
        .padding(.vertical, LivelyBrand.Spacing.tiny)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.xs, style: .continuous)
                .fill(LivelyBrand.inverseSurface)
        )
        .accessibilityLabel("Live")
    }

    private var energyCard: some View {
        VStack(spacing: LivelyBrand.Spacing.sm) {
            VStack(spacing: LivelyBrand.Spacing.xs) {
                Text("Paused to save battery")
                    .font(LivelyBrand.Typography.label)
                    .foregroundStyle(LivelyBrand.onSurface)
                Text(energyStatusLine)
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: LivelyBrand.Spacing.sm) {
                LivelySecondaryButton(title: "Adjust Limit") {
                    openWorkspace(.settings, section: .playback)
                }
                LivelyPrimaryButton(title: "Resume", systemImage: "play") {
                    resumeFromEnergyPause()
                }
            }
        }
        .padding(LivelyBrand.Spacing.md)
        .frame(maxWidth: 280)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .fill(LivelyBrand.surfaceContainerLowest)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    private var energyStatusLine: String {
        if wallpaperController.isLowPowerMode && !wallpaperController.isBatteryPaused {
            return "Low Power Mode · Resumes when it turns off"
        }
        return "Below \(energyThreshold)% limit · Resumes on power"
    }

    private var scaleMenu: some View {
        Menu {
            Button("Fill") { setGravity(.fill) }
            Button("Fit") { setGravity(.fit) }
            Button("Stretch") { setGravity(.stretch) }
        } label: {
            HStack(spacing: LivelyBrand.Spacing.xs) {
                Text(currentWallpaper?.videoGravity.title ?? VideoGravity.fill.title)
                    .font(LivelyBrand.Typography.labelMd)
                PhIcon(systemName: "chevron.down", size: 16)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
            }
            .foregroundStyle(LivelyBrand.onSurface)
            .padding(.horizontal, LivelyBrand.Spacing.md)
            .frame(height: LivelyBrand.Spacing.controlMin)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm, style: .continuous)
                    .fill(LivelyBrand.surfaceContainerLowest)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm, style: .continuous)
                    .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
            )
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel("Scale")
    }

    // MARK: - Quick switch

    private var quickItems: [LibraryWallpaper] {
        Array(library.items.prefix(4))
    }

    private var quickSwitch: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
            HStack {
                Text("Quick Switch")
                    .font(LivelyBrand.Typography.labelMd)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                Spacer()
                if !quickItems.isEmpty {
                    Text("\(quickItems.count) recent")
                        .font(LivelyBrand.Typography.labelSm)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                }
            }
            if quickItems.isEmpty {
                Text("No wallpapers yet. Add one from the Library.")
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: LivelyBrand.Spacing.controlMin)
            } else {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: LivelyBrand.Spacing.sm),
                        GridItem(.flexible(), spacing: LivelyBrand.Spacing.sm)
                    ],
                    spacing: LivelyBrand.Spacing.sm
                ) {
                    ForEach(quickItems) { item in
                        quickSwitchButton(item)
                    }
                }
            }
        }
    }

    private func quickSwitchButton(_ item: LibraryWallpaper) -> some View {
        let selected = isCurrent(item)
        return Button {
            assign(item)
        } label: {
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                if let url = library.resolvedURL(for: item) {
                    VideoThumbnailView(url: url, height: 64, cornerRadius: LivelyBrand.Radius.xs, showLabels: false)
                } else {
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.xs, style: .continuous)
                        .fill(LivelyBrand.surfaceContainer)
                        .frame(height: 64)
                }
                Text(item.name)
                    .font(LivelyBrand.Typography.labelSm)
                    .foregroundStyle(LivelyBrand.onSurface)
                    .lineLimit(1)
                    .padding(.horizontal, LivelyBrand.Spacing.xs)
            }
            .padding(LivelyBrand.Spacing.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.md, style: .continuous)
                    .fill(selected ? LivelyBrand.surfaceContainerLowest : LivelyBrand.surfaceContainerLow)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.md, style: .continuous)
                    .strokeBorder(
                        selected ? LivelyBrand.onSurface : LivelyBrand.outlineVariant,
                        lineWidth: selected ? 2 : 1
                    )
            )
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Set \(item.name)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var expandRow: some View {
        Button {
            openWorkspace(.displays)
        } label: {
            HStack(spacing: LivelyBrand.Spacing.sm) {
                PhIcon(systemName: "arrow.up.left.and.arrow.down.right", size: 16)
                Text("Expand App")
                    .font(LivelyBrand.Typography.label)
                Spacer(minLength: 0)
            }
            .foregroundStyle(LivelyBrand.onSurface)
            .padding(.horizontal, LivelyBrand.Spacing.md)
            .frame(height: LivelyBrand.Spacing.controlMin)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm, style: .continuous)
                    .fill(LivelyBrand.surfaceContainerLow)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm, style: .continuous)
                    .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
            )
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Expand App")
    }

    // MARK: - More menu

    private var moreMenu: some View {
        LivelyMenuSurface {
            LivelyMenuRow(
                title: allAssignedMuted ? "Unmute All Displays" : "Mute All Displays",
                systemImage: allAssignedMuted ? "speaker.wave.2" : "speaker.slash"
            ) {
                toggleMuteAllDisplays()
            }
            LivelyMenuRow(title: "Reveal Video in Finder", systemImage: "folder") {
                revealCurrentVideo()
            }
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(height: 1)
                .padding(.vertical, LivelyBrand.Spacing.xs)
                .accessibilityHidden(true)
            LivelyMenuRow(title: "Quit Lively", systemImage: "power", isDestructive: true) {
                NSApp.terminate(nil)
            }
        }
    }

    // MARK: - Playback facts

    private var activeSpace: ScreenSpace? {
        let screens = spaceMonitor.screenSpaces
        if let main = NSScreen.main {
            let id = SpaceMonitor.displayID(for: main)
            if let match = screens.first(where: { $0.id == id }) {
                return match
            }
        }
        return screens.first
    }

    private var currentWallpaper: DynamicWallpaper? {
        guard let key = activeSpace?.spaceKey else { return nil }
        return configStore.configs[key]?.dynamicWallpaper
    }

    private var logicalURL: URL? {
        currentWallpaper?.url(for: NSApp.effectiveAppearance)
    }

    private var wallpaperIdentity: String {
        guard let wall = currentWallpaper else { return "" }
        return "\(wall.mode.rawValue)|\(wall.staticURL?.path ?? "")|\(wall.lightURL?.path ?? "")|\(wall.darkURL?.path ?? "")|\(wall.videoGravity.rawValue)|\(wall.isMuted)"
    }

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

    private var energyThreshold: Int {
        if wallpaperController.isForcedBatteryPause {
            return Int(AppPreferences.forcedBatteryPausePercent.rounded())
        }
        return Int(preferences.batteryPauseThreshold.rounded())
    }

    private var previewTitle: String {
        guard let url = logicalURL else { return "No wallpaper" }
        if let item = library.items.first(where: { sameFile(library.fileURL(for: $0), url) }) {
            return item.name
        }
        let stem = url.deletingPathExtension().lastPathComponent
        return stem.isEmpty ? "Wallpaper" : stem
    }

    private var previewFileName: String? {
        guard let url = logicalURL else { return nil }
        let name = url.lastPathComponent
        let stem = url.deletingPathExtension().lastPathComponent
        if stem == previewTitle { return nil }
        return name
    }

    private var assignedWallpapers: [(key: String, wallpaper: DynamicWallpaper)] {
        spaceMonitor.screenSpaces.compactMap { space in
            guard let wallpaper = configStore.configs[space.spaceKey]?.dynamicWallpaper else { return nil }
            return (space.spaceKey, wallpaper)
        }
    }

    private var allAssignedMuted: Bool {
        let walls = assignedWallpapers
        return !walls.isEmpty && walls.allSatisfy(\.wallpaper.isMuted)
    }

    // MARK: - Actions

    private func dismissMoreMenu() {
        guard showMore else { return }
        withAnimation(reduceMotion ? nil : LivelyBrand.Motion.exit) {
            showMore = false
        }
    }

    private func openWorkspace(_ tab: LivelyTab, section: SettingsSection? = nil) {
        dismissMoreMenu()
        var info = ["tab": tab.rawValue]
        if let section {
            info["section"] = section.rawValue
        }
        NotificationCenter.default.post(name: .livelyOpenWorkspace, object: nil, userInfo: info)
    }

    private func refreshPreviewURL() {
        guard let key = activeSpace?.spaceKey else {
            previewURL = nil
            return
        }
        let appearance = NSApp.effectiveAppearance
        previewURL = configStore.resolvedURL(for: key, appearance: appearance)
            ?? configStore.configs[key]?.dynamicWallpaper.url(for: appearance)
    }

    private func syncMotion() {
        if reduceMotion || !isEnergyPaused {
            batteryPulse = false
        } else if !batteryPulse {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                batteryPulse = true
            }
        }
        if reduceMotion || !isPlaying {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { breathe = false }
        } else if !breathe {
            withAnimation(.easeInOut(duration: 7).repeatForever(autoreverses: true)) {
                breathe = true
            }
        }
    }

    private func resumeFromEnergyPause() {
        wallpaperController.resumeFromBatterySaver()
        AccessibilityNotification.Announcement("Playback resumed.").post()
    }

    private func assign(_ item: LibraryWallpaper) {
        guard let url = library.resolvedURL(for: item) else { return }
        let spaceKey = activeSpace?.spaceKey
            ?? library.spaceKeyTarget
            ?? spaceMonitor.screenSpaces.first?.spaceKey
        guard let spaceKey else { return }
        var wallpaper = configStore.configs[spaceKey]?.dynamicWallpaper ?? DynamicWallpaper()
        wallpaper.mode = .staticVideo
        wallpaper.staticURL = url
        configStore.assign(dynamicWallpaper: wallpaper, toSpaceKey: spaceKey)
        AccessibilityNotification.Announcement("Playing \(item.name).").post()
    }

    private func setGravity(_ gravity: VideoGravity) {
        guard let key = activeSpace?.spaceKey, let wallpaper = currentWallpaper else { return }
        configStore.updateDisplaySettings(
            for: key,
            gravity: gravity,
            isMuted: wallpaper.isMuted,
            volume: wallpaper.volume
        )
    }

    private func toggleMuteAllDisplays() {
        dismissMoreMenu()
        let targets = assignedWallpapers
        guard !targets.isEmpty else { return }
        let mute = targets.contains { !$0.wallpaper.isMuted }
        for target in targets {
            configStore.updateDisplaySettings(
                for: target.key,
                gravity: target.wallpaper.videoGravity,
                isMuted: mute,
                volume: mute ? 0 : target.wallpaper.volume
            )
        }
    }

    private func revealCurrentVideo() {
        dismissMoreMenu()
        refreshPreviewURL()
        guard let url = previewURL else { return }
        let started = url.startAccessingSecurityScopedResource()
        NSWorkspace.shared.activateFileViewerSelecting([url])
        if started { url.stopAccessingSecurityScopedResource() }
    }

    private func isCurrent(_ item: LibraryWallpaper) -> Bool {
        guard let current = logicalURL else { return false }
        return sameFile(library.fileURL(for: item), current)
    }

    private func sameFile(_ lhs: URL, _ rhs: URL) -> Bool {
        lhs.standardizedFileURL.path == rhs.standardizedFileURL.path
    }
}
