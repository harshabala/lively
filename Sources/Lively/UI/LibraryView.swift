import SwiftUI
import AppKit

public struct LibraryView: View {
    @ObservedObject public var spaceMonitor: SpaceMonitor
    @ObservedObject public var configStore: ConfigStore
    @ObservedObject public var libraryManager: WallpaperLibraryManager

    @ViewState private var addError: String?
    @ViewState private var assignToAll = false
    @ViewState private var pendingRemoval: LibraryWallpaper?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        spaceMonitor: SpaceMonitor,
        configStore: ConfigStore,
        libraryManager: WallpaperLibraryManager
    ) {
        self.spaceMonitor = spaceMonitor
        self.configStore = configStore
        self.libraryManager = libraryManager
    }

    public var body: some View {
        ZStack {
            VStack(spacing: 0) {
                LibraryHeader(
                    spaceMonitor: spaceMonitor,
                    libraryManager: libraryManager,
                    assignToAll: $assignToAll
                )

                if let addError {
                    errorBanner(addError)
                        .padding(.horizontal, LivelyBrand.Spacing.lg)
                        .padding(.bottom, LivelyBrand.Spacing.sm)
                        .background(LivelyBrand.surfaceContainerLowest)
                        .transition(LivelyBrand.contentTransition)
                }

                ZStack {
                    if libraryManager.items.isEmpty {
                        emptyState
                            .transition(LivelyBrand.contentTransition)
                    } else {
                        LibraryGrid(
                            libraryManager: libraryManager,
                            configStore: configStore,
                            spaceMonitor: spaceMonitor,
                            assignToAll: assignToAll,
                            addError: $addError,
                            pendingRemoval: $pendingRemoval
                        )
                        .transition(LivelyBrand.contentTransition)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(LivelyBrand.surfaceContainerLow)
                .animation(reduceMotion ? nil : LivelyBrand.Motion.normal, value: libraryManager.items.isEmpty)
            }
            .background(LivelyBrand.surfaceContainerLowest)
            .accessibilityHidden(pendingRemoval != nil)

            if let pendingRemoval {
                LibraryRemoveDialog(
                    name: pendingRemoval.name,
                    onCancel: { self.pendingRemoval = nil },
                    onRemove: {
                        libraryManager.remove(pendingRemoval)
                        self.pendingRemoval = nil
                    }
                )
                .transition(.opacity)
                .zIndex(2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(LivelyBrand.foreground)
        .animation(reduceMotion ? nil : LivelyBrand.Motion.normal, value: pendingRemoval?.id)
        .onAppear {
            reconcileTargetDisplay()
        }
        .onChange(of: spaceMonitor.screenSpaces) { _, _ in
            reconcileTargetDisplay()
        }
    }

    // MARK: - Empty

    private var emptyState: some View {
        VStack(spacing: LivelyBrand.Spacing.md) {
            PhIcon(systemName: "film", size: 28)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .frame(width: 48, height: 48)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.xl)
                        .fill(LivelyBrand.surfaceContainerLowest)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.xl)
                        .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                )
                .accessibilityHidden(true)

            Text("Your wallpaper library is empty")
                .font(LivelyBrand.Typography.title)
                .foregroundStyle(LivelyBrand.onSurface)

            Text("Drop an MP4, MOV, or M4V video here, or add one from Finder to start building your collection.")
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 340)

            HStack(spacing: LivelyBrand.Spacing.sm) {
                LivelyPrimaryButton(title: "Add Video", systemImage: "plus") {
                    presentAddVideo()
                }
                .accessibilityHint("Opens the Add Video sheet.")
                LivelySecondaryButton(title: "Browse Starter Loops") {
                    if let url = URL(string: "https://github.com/harshabala/Lively/blob/master/docs/VIDEO_CREDITS.md") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
            .padding(.top, LivelyBrand.Spacing.sm)
        }
        .padding(LivelyBrand.Spacing.xl)
        .background(LivelyBrand.surfaceContainerLowest, in: RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
        )
        .contentShape(Rectangle())
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { @Sendable url, _ in
                guard let url else { return }
                Task { @MainActor in _ = try? WallpaperLibraryManager.shared.add(from: url) }
            }
            return true
        }
        .padding(LivelyBrand.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
    }

    // MARK: - Actions

    private func presentAddVideo() {
        withAnimation(reduceMotion ? nil : LivelyBrand.Motion.exit) {
            addError = nil
        }
        NotificationCenter.default.post(name: .livelyPresentAddVideo, object: nil)
    }

    private func reconcileTargetDisplay() {
        let keys = spaceMonitor.screenSpaces.map(\.spaceKey)
        if keys.count < 2 {
            assignToAll = false
        }
        if let target = libraryManager.spaceKeyTarget, keys.contains(target) {
            return
        }
        libraryManager.spaceKeyTarget = keys.first
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            PhIcon(systemName: "exclamationmark.triangle.fill", size: 16)
                .foregroundStyle(LivelyBrand.error)
                .accessibilityHidden(true)
            Text(message)
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onErrorContainer)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: LivelyBrand.Spacing.sm)
            Button {
                withAnimation(reduceMotion ? nil : LivelyBrand.Motion.exit) {
                    addError = nil
                }
            } label: {
                PhIcon(systemName: "xmark", size: 16)
                    .foregroundStyle(LivelyBrand.onErrorContainer)
                    .frame(width: LivelyBrand.Spacing.controlMin, height: LivelyBrand.Spacing.controlMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
            .accessibilityLabel("Dismiss error")
        }
        .padding(LivelyBrand.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .fill(LivelyBrand.errorContainer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Header

/// Title, shuffle controls, and assign target. This is the only library view
/// that observes `AppPreferences`, so a shuffle or appearance change does not
/// rebuild the grid.
private struct LibraryHeader: View {
    @ObservedObject var spaceMonitor: SpaceMonitor
    @ObservedObject var libraryManager: WallpaperLibraryManager
    @Binding var assignToAll: Bool

    @ViewState private var showCadenceMenu = false
    @ObservedObject private var preferences = AppPreferences.shared

    private var librarySummary: String {
        let count = libraryManager.items.count
        if count == 0 { return "0 videos in your local collection \u{00B7} MP4, MOV, M4V" }
        return "\(count) saved loops \u{00B7} Assign any wallpaper to a display or Space"
    }

    private var showsAssignPicker: Bool {
        spaceMonitor.screenSpaces.count > 1
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: LivelyBrand.Spacing.lg) {
                headerTitles
                Spacer(minLength: LivelyBrand.Spacing.lg)
                if !libraryManager.items.isEmpty { shuffleControls }
                if showsAssignPicker {
                    assignPicker
                }
            }
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
                headerTitles
                if !libraryManager.items.isEmpty { shuffleControls }
                if showsAssignPicker {
                    assignPicker
                }
            }
        }
        .padding(.horizontal, LivelyBrand.Spacing.lg)
        .padding(.vertical, LivelyBrand.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LivelyBrand.surfaceContainerLowest)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(height: 1)
        }
    }

    private var headerTitles: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Wallpaper Library")
                .font(LivelyBrand.Typography.headlineMd)
                .foregroundStyle(LivelyBrand.onSurface)
            Text(librarySummary)
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var assignPicker: some View {
        LibraryAssignPicker(
            spaces: spaceMonitor.screenSpaces,
            targetKey: $libraryManager.spaceKeyTarget,
            assignToAll: $assignToAll
        )
    }

    private var shuffleControls: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            Button {
                preferences.shuffleEnabled.toggle()
            } label: {
                HStack(spacing: LivelyBrand.Spacing.xs) {
                    PhIcon(systemName: "shuffle", size: 16)
                        .foregroundStyle(preferences.shuffleEnabled ? LivelyBrand.primary : LivelyBrand.onSurfaceVariant)
                    Text("Shuffle")
                        .font(LivelyBrand.Typography.labelSm)
                }
                .foregroundStyle(LivelyBrand.onSurface)
                .padding(.horizontal, LivelyBrand.Spacing.md)
                .frame(height: LivelyBrand.Spacing.controlMin)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .fill(LivelyBrand.surfaceContainerLow)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                )
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Shuffle")
            .accessibilityValue(preferences.shuffleEnabled ? "On" : "Off")
            .accessibilityAddTraits(preferences.shuffleEnabled ? .isSelected : [])

            Button {
                showCadenceMenu.toggle()
            } label: {
                HStack(spacing: LivelyBrand.Spacing.xs) {
                    PhIcon(systemName: "clock", size: 14)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    Text(preferences.shuffleMenuTitle)
                        .font(LivelyBrand.Typography.labelSm)
                        .lineLimit(1)
                    PhIcon(systemName: "chevron.down", size: 14)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                }
                .foregroundStyle(LivelyBrand.onSurface)
                .padding(.horizontal, LivelyBrand.Spacing.md)
                .frame(height: LivelyBrand.Spacing.controlMin)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .fill(LivelyBrand.surfaceContainerLowest)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                )
            }
            .buttonStyle(PressScaleButtonStyle())
            .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
            .accessibilityLabel("Shuffle cadence")
            .accessibilityValue(preferences.shuffleMenuTitle)
            .popover(isPresented: $showCadenceMenu, arrowEdge: .top) {
                LibraryCadenceMenu(preferences: preferences) { cadence in
                    if let cadence {
                        preferences.shuffleCadence = cadence
                        preferences.shuffleEnabled = true
                    } else {
                        preferences.shuffleEnabled = false
                    }
                    showCadenceMenu = false
                }
                .presentationBackground(.clear)
            }
        }
    }
}

// MARK: - Grid

/// Wallpaper grid and cards. Does not observe `AppPreferences`, so shuffle,
/// appearance, and last-shuffle updates do not rebuild cards or stat files.
/// The index already drops missing files in `reconcileMissingFiles()`.
private struct LibraryGrid: View {
    @ObservedObject var libraryManager: WallpaperLibraryManager
    @ObservedObject var configStore: ConfigStore
    @ObservedObject var spaceMonitor: SpaceMonitor
    var assignToAll: Bool
    @Binding var addError: String?
    @Binding var pendingRemoval: LibraryWallpaper?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var showsAssignPicker: Bool {
        spaceMonitor.screenSpaces.count > 1
    }

    var body: some View {
        GeometryReader { proxy in
            let columns = libraryColumnCount(width: proxy.size.width)
            ScrollView {
                LazyVGrid(
                    columns: Array(
                        repeating: GridItem(.flexible(), spacing: LivelyBrand.Spacing.md),
                        count: columns
                    ),
                    spacing: LivelyBrand.Spacing.md
                ) {
                    ForEach(libraryManager.items) { item in
                        libraryCard(item)
                    }
                }
                .padding(LivelyBrand.Spacing.lg)
            }
            .scrollIndicators(.automatic)
            .scrollContentBackground(.hidden)
        }
    }

    /// Three columns once a card can stay at least 220pt; otherwise two, then one.
    private func libraryColumnCount(width: CGFloat) -> Int {
        let content = width - LivelyBrand.Spacing.lg * 2
        guard content > 0 else { return 1 }
        let minCard: CGFloat = 220
        let gap = LivelyBrand.Spacing.md
        let fitted = Int((content + gap) / (minCard + gap))
        return min(3, max(1, fitted))
    }

    private func libraryCard(_ item: LibraryWallpaper) -> some View {
        let fileURL = libraryManager.fileURL(for: item)
        return LibraryCard(
            item: item,
            fileURL: fileURL,
            onApply: { url in
                applyWallpaper(localURL: url)
            },
            onApplyAll: { url in
                applyWallpaperToAllDisplays(localURL: url)
            },
            showApplyAll: showsAssignPicker,
            onRemove: {
                libraryManager.remove(item)
            },
            playbackStatus: playbackStatus(for: fileURL),
            confirmsApplyAll: assignToAll && showsAssignPicker,
            onRequestRemove: {
                pendingRemoval = item
            }
        )
    }

    private func playbackStatus(for url: URL) -> String? {
        let spaces = spaceMonitor.screenSpaces
        let matches = spaces.enumerated().compactMap { index, space -> Int? in
            isAssigned(url, to: space.spaceKey) ? index + 1 : nil
        }
        guard !matches.isEmpty else { return nil }

        if assignToAll, showsAssignPicker, matches.count == spaces.count {
            return "Playing on all displays"
        }

        let key = libraryManager.spaceKeyTarget ?? spaces.first?.spaceKey
        guard let key, let index = spaces.firstIndex(where: { $0.spaceKey == key }) else { return nil }
        guard matches.contains(index + 1) else { return nil }
        return "Playing on Display \(index + 1)"
    }

    private func isAssigned(_ url: URL, to spaceKey: String) -> Bool {
        guard let wallpaper = configStore.configs[spaceKey]?.dynamicWallpaper,
              wallpaper.mode == .staticVideo,
              let assigned = wallpaper.staticURL else { return false }
        return assigned.standardizedFileURL.path == url.standardizedFileURL.path
    }

    private func applyWallpaper(localURL: URL) {
        let targetKey = libraryManager.spaceKeyTarget ?? spaceMonitor.screenSpaces.first?.spaceKey
        guard let spaceKey = targetKey else {
            withAnimation(reduceMotion ? nil : LivelyBrand.Motion.normal) {
                addError = "No display available to apply this wallpaper."
            }
            return
        }
        var wallpaperConfig = configStore.configs[spaceKey]?.dynamicWallpaper ?? DynamicWallpaper()
        wallpaperConfig.mode = .staticVideo
        wallpaperConfig.staticURL = localURL
        configStore.assign(dynamicWallpaper: wallpaperConfig, toSpaceKey: spaceKey)
        withAnimation(reduceMotion ? nil : LivelyBrand.Motion.exit) {
            addError = nil
        }
    }

    private func applyWallpaperToAllDisplays(localURL: URL) {
        let keys = spaceMonitor.screenSpaces.map(\.spaceKey)
        guard !keys.isEmpty else {
            withAnimation(reduceMotion ? nil : LivelyBrand.Motion.normal) {
                addError = "No display available to apply this wallpaper."
            }
            return
        }
        configStore.applyStaticWallpaper(localURL, toAllSpaceKeys: keys)
        withAnimation(reduceMotion ? nil : LivelyBrand.Motion.exit) {
            addError = nil
        }
    }
}

// MARK: - Assign picker

private struct LibraryAssignPicker: View {
    let spaces: [ScreenSpace]
    @Binding var targetKey: String?
    @Binding var assignToAll: Bool
    @ViewState private var hoveredKey: String?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            Text("Assign to")
                .font(LivelyBrand.Typography.labelSm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)

            HStack(spacing: 0) {
                ForEach(Array(spaces.enumerated()), id: \.element.spaceKey) { _, space in
                    segment(
                        title: space.displayName,
                        key: space.spaceKey,
                        selected: !assignToAll && targetKey == space.spaceKey
                    ) {
                        assignToAll = false
                        targetKey = space.spaceKey
                    }
                }
                segment(title: "All Displays", key: "all-displays", selected: assignToAll) {
                    assignToAll = true
                }
            }
            .padding(LivelyBrand.Spacing.tiny)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                    .fill(LivelyBrand.surfaceContainer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                    .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
            )
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Target display")
        }
    }

    private var segmentSelectedFill: Color {
        colorScheme == .dark ? LivelyBrand.surfaceContainerHighest : LivelyBrand.surfaceContainerLowest
    }

    private func segment(title: String, key: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(LivelyBrand.Typography.labelSm)
                .foregroundStyle((selected || hoveredKey == key) ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
                .lineLimit(1)
                .padding(.horizontal, LivelyBrand.Spacing.md)
                .padding(.vertical, LivelyBrand.Spacing.xs)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .fill(selected ? segmentSelectedFill : Color.clear)
                        .shadow(
                            color: selected ? LivelyBrand.Shadow.color : .clear,
                            radius: selected ? 2 : 0,
                            x: 0,
                            y: selected ? 1 : 0
                        )
                )
        }
        .buttonStyle(PressScaleButtonStyle())
        .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .onHover { hovering in
            if hovering {
                hoveredKey = key
            } else if hoveredKey == key {
                hoveredKey = nil
            }
        }
    }
}

// MARK: - Card

public struct LibraryCard: View {
    public let item: LibraryWallpaper
    public let fileURL: URL?
    public let onApply: @MainActor (URL) -> Void
    public let onApplyAll: @MainActor (URL) -> Void
    public var showApplyAll: Bool = false
    public let onRemove: @MainActor () -> Void
    /// Live status for the current assign target, such as "Playing on Display 1".
    public var playbackStatus: String? = nil
    /// When true, Set Wallpaper confirms before applying to every display.
    public var confirmsApplyAll: Bool = false
    /// When set, Remove from Library asks the parent to present confirmation.
    public var onRequestRemove: (@MainActor () -> Void)? = nil

    @ViewState private var showActions = false
    @ViewState private var showRemoveConfirm = false
    @ViewState private var showApplyAllConfirm = false

    public var body: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
            LibraryThumbnail(url: fileURL, name: item.name)

            VStack(alignment: .leading, spacing: 0) {
                Text(item.name)
                    .font(LivelyBrand.Typography.title)
                    .foregroundStyle(LivelyBrand.onSurface)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let summary = item.media?.summary, !summary.isEmpty {
                    Text(summary)
                        .font(LivelyBrand.Typography.mono)
                        .monospacedDigit()
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                        .lineLimit(1)
                }
            }

            footer
        }
        .padding(LivelyBrand.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .fill(LivelyBrand.surfaceContainerLowest)
        )
        .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(
                    playbackStatus == nil ? LivelyBrand.outlineVariant : LivelyBrand.onSurface,
                    lineWidth: playbackStatus == nil ? 1 : 2
                )
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(cardAccessibilityLabel)
        .accessibilityAddTraits(playbackStatus == nil ? [] : .isSelected)
        .confirmationDialog(
            "Apply this wallpaper to every connected display?",
            isPresented: $showApplyAllConfirm,
            titleVisibility: .visible
        ) {
            Button("Apply to All Displays") {
                if let fileURL {
                    onApplyAll(fileURL)
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog(
            "Remove \"\(item.name)\" from Lively?",
            isPresented: $showRemoveConfirm,
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                onRemove()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the wallpaper from your Lively library. Displays already using it keep that assignment. Your original file is not deleted.")
        }
    }

    private var cardAccessibilityLabel: String {
        if let playbackStatus {
            return "\(item.name), \(playbackStatus)"
        }
        if fileURL == nil {
            return "\(item.name), file missing"
        }
        return "\(item.name) wallpaper"
    }

    private var footer: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            if let playbackStatus {
                HStack(spacing: LivelyBrand.Spacing.xs) {
                    Circle()
                        .fill(LivelyBrand.primary)
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                    Text(playbackStatus)
                        .font(LivelyBrand.Typography.labelSm)
                        .foregroundStyle(LivelyBrand.onSurface)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .accessibilityElement(children: .combine)
            } else if fileURL != nil {
                Button {
                    if confirmsApplyAll {
                        showApplyAllConfirm = true
                    } else if let fileURL {
                        onApply(fileURL)
                    }
                } label: {
                    Text("Set Wallpaper")
                        .font(LivelyBrand.Typography.labelSm)
                        .foregroundStyle(LivelyBrand.onSurface)
                        .padding(.horizontal, LivelyBrand.Spacing.md)
                        .frame(height: LivelyBrand.Spacing.controlMin)
                        .background(
                            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                                .fill(LivelyBrand.surfaceContainerLow)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                        )
                }
                .buttonStyle(PressScaleButtonStyle())
                .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
                .accessibilityLabel("Set \(item.name) as wallpaper")
                .accessibilityHint(
                    confirmsApplyAll
                        ? "Asks before assigning this wallpaper to every display."
                        : "Assigns this wallpaper to the selected display."
                )
            } else {
                Text("File missing")
                    .font(LivelyBrand.Typography.labelSm)
                    .foregroundStyle(LivelyBrand.error)
            }

            Spacer(minLength: LivelyBrand.Spacing.sm)

            actionsButton
        }
        .padding(.top, LivelyBrand.Spacing.sm)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(height: 1)
        }
    }

    private var actionsButton: some View {
        Button {
            showActions.toggle()
        } label: {
            PhIcon(systemName: "ellipsis", size: 16)
                .foregroundStyle(showActions ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
                .frame(width: LivelyBrand.Spacing.controlMin, height: LivelyBrand.Spacing.controlMin)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .fill(showActions ? LivelyBrand.surfaceContainerHigh : LivelyBrand.surfaceContainerLow)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .strokeBorder(showActions ? LivelyBrand.outline : LivelyBrand.outlineVariant, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
        }
        .buttonStyle(PressScaleButtonStyle())
        .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
        .help("\(item.name) actions")
        .accessibilityLabel("\(item.name) actions")
        .accessibilityHint("Apply, reveal, or remove this wallpaper.")
        .popover(isPresented: $showActions, arrowEdge: .bottom) {
            actionsMenu
                .presentationBackground(.clear)
        }
    }

    private var actionsMenu: some View {
        LibraryFloatingMenu {
            if showApplyAll, fileURL != nil {
                LivelyMenuRow(title: "Apply to All Displays", systemImage: "display") {
                    showActions = false
                    showApplyAllConfirm = true
                }
            }
            if let fileURL {
                LivelyMenuRow(title: "Reveal in Finder", systemImage: "folder") {
                    showActions = false
                    NSWorkspace.shared.activateFileViewerSelecting([fileURL])
                }
            }
            if fileURL != nil {
                Rectangle()
                    .fill(LivelyBrand.outlineVariant)
                    .frame(height: 1)
                    .padding(.vertical, LivelyBrand.Spacing.xs)
                    .accessibilityHidden(true)
            }
            LivelyMenuRow(title: "Remove from Library", systemImage: "trash", isDestructive: true) {
                showActions = false
                if let onRequestRemove {
                    onRequestRemove()
                } else {
                    showRemoveConfirm = true
                }
            }
        }
    }
}

// MARK: - Thumbnail

private struct LibraryThumbnail: View {
    let url: URL?
    let name: String

    var body: some View {
        Color.clear
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    thumbnail(height: max(proxy.size.height, 1))
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.md))
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                    .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
            )
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                    .fill(LivelyBrand.surfaceContainer)
            )
            .accessibilityLabel("\(name) wallpaper preview")
    }

    @ViewBuilder
    private func thumbnail(height: CGFloat) -> some View {
        if let url {
            VideoThumbnailView(
                url: url,
                height: height,
                cornerRadius: LivelyBrand.Radius.md,
                showLabels: false
            )
        } else {
            ZStack {
                LivelyBrand.surfaceContainer
                PhIcon(systemName: "film", size: 16)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
            }
        }
    }
}

// MARK: - Remove confirmation

private struct LibraryRemoveDialog: View {
    let name: String
    let onCancel: () -> Void
    let onRemove: () -> Void

    var body: some View {
        ZStack {
            LivelyBrand.overlayBackground
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)

            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
                HStack(alignment: .top, spacing: LivelyBrand.Spacing.md) {
                    PhIcon(systemName: "trash", size: 16)
                        .foregroundStyle(LivelyBrand.onErrorContainer)
                        .frame(
                            width: LivelyBrand.Spacing.controlMin + LivelyBrand.Spacing.sm,
                            height: LivelyBrand.Spacing.controlMin + LivelyBrand.Spacing.sm
                        )
                        .background(
                            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                                .fill(LivelyBrand.errorContainer)
                        )
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                        Text("Remove \"\(name)\" from Lively?")
                            .font(LivelyBrand.Typography.title)
                            .foregroundStyle(LivelyBrand.onSurface)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("This removes the wallpaper from your Lively library. Displays already using it keep that assignment. Your original file is not deleted.")
                            .font(LivelyBrand.Typography.bodySm)
                            .foregroundStyle(LivelyBrand.onSurfaceVariant)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                HStack(spacing: LivelyBrand.Spacing.sm) {
                    Spacer(minLength: 0)
                    LivelySecondaryButton(title: "Cancel", action: onCancel)
                        .keyboardShortcut(.cancelAction)
                    LibraryDestructiveButton(title: "Remove", action: onRemove)
                }
                .padding(.top, LivelyBrand.Spacing.sm)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(LivelyBrand.outlineVariant)
                        .frame(height: 1)
                }
            }
            .padding(LivelyBrand.Spacing.lg)
            .frame(maxWidth: 400)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.xl)
                    .fill(LivelyBrand.surfaceContainerLowest)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.xl)
                    .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
            )
            .padding(LivelyBrand.Spacing.lg)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
    }
}

/// 200pt floating menu. Same surface in light and dark; tokens adapt.
private struct LibraryFloatingMenu<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
            content()
        }
        .padding(LivelyBrand.Spacing.xs)
        .frame(width: 200, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .fill(LivelyBrand.surfaceContainerLowest)
                .shadow(color: LivelyBrand.Shadow.color, radius: 12, x: 0, y: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }
}

private struct LibraryCadenceMenu: View {
    @ObservedObject var preferences: AppPreferences
    let onSelect: (ShuffleCadence?) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LibraryFloatingMenu {
            ForEach(ShuffleCadence.allCases) { cadence in
                row(
                    cadence.title,
                    selected: preferences.shuffleEnabled && preferences.shuffleCadence == cadence
                ) {
                    onSelect(cadence)
                }
            }
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(height: 1)
                .padding(.vertical, LivelyBrand.Spacing.xs)
                .accessibilityHidden(true)
            row("Off", selected: !preferences.shuffleEnabled, muted: true) {
                onSelect(nil)
            }
        }
    }

    private var selectedFill: Color {
        colorScheme == .dark ? LivelyBrand.surfaceContainerHigh : LivelyBrand.surfaceContainer
    }

    private func row(
        _ title: String,
        selected: Bool,
        muted: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: LivelyBrand.Spacing.sm) {
                Text(title)
                    .font(selected ? LivelyBrand.Typography.labelMd : LivelyBrand.Typography.bodySm)
                    .foregroundStyle(muted && !selected ? LivelyBrand.onSurfaceVariant : LivelyBrand.onSurface)
                Spacer(minLength: 0)
                if selected {
                    PhIcon(systemName: "checkmark", size: 14)
                        .foregroundStyle(LivelyBrand.onSurface)
                }
            }
            .padding(.horizontal, LivelyBrand.Spacing.md)
            .padding(.vertical, LivelyBrand.Spacing.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                    .fill(selected ? selectedFill : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct LibraryDestructiveButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(LivelyBrand.Typography.label)
                .foregroundStyle(LivelyBrand.onError)
                .padding(.horizontal, LivelyBrand.Spacing.md)
                .frame(height: LivelyBrand.Spacing.controlMin)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .fill(LivelyBrand.error)
                )
                .contentShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
        }
        .buttonStyle(PressScaleButtonStyle())
        .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
    }
}
