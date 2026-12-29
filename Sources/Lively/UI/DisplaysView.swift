import SwiftUI
import AppKit

// MARK: - DisplaysView

public struct DisplaysView: View {
    @ObservedObject public var spaceMonitor: SpaceMonitor
    @ObservedObject public var configStore: ConfigStore
    @ObservedObject private var preferences = AppPreferences.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewState private var displayedDays: Int = 0
    @ViewState private var selectedSpaceID: String?

    public init(spaceMonitor: SpaceMonitor, configStore: ConfigStore) {
        self.spaceMonitor = spaceMonitor
        self.configStore = configStore
    }

    public var body: some View {
        Group {
            if spaceMonitor.isRefreshing && spaceMonitor.screenSpaces.isEmpty {
                detectingView
                    .padding(LivelyBrand.Spacing.lg)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else if spaceMonitor.screenSpaces.isEmpty {
                emptyDisplaysView
                    .padding(LivelyBrand.Spacing.lg)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                displayWorkspace
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LivelyBrand.surfaceContainerLowest)
        .foregroundStyle(LivelyBrand.foreground)
        .animation(reduceMotion ? nil : LivelyBrand.Motion.normal, value: spaceMonitor.screenSpaces.isEmpty)
        .animation(reduceMotion ? nil : LivelyBrand.Motion.normal, value: spaceMonitor.isRefreshing)
    }

    // MARK: - First-run tip

    private var displaysTipStrip: some View {
        HStack(alignment: .top, spacing: LivelyBrand.Spacing.sm) {
            PhIcon(systemName: "lightbulb", size: 16)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .frame(width: LivelyBrand.Spacing.controlMin, height: LivelyBrand.Spacing.controlMin)

            Text("Drop a video on a display card, or click the zone to browse. H.264 / HEVC only.")
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurface)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: LivelyBrand.Spacing.xs)

            Button {
                preferences.hasDismissedDisplaysTip = true
            } label: {
                PhIcon(systemName: "xmark", size: 16)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .frame(width: LivelyBrand.Spacing.controlMin, height: LivelyBrand.Spacing.controlMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
            .accessibilityLabel("Dismiss tip")
        }
        .padding(LivelyBrand.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .fill(LivelyBrand.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    private var selectedSpaceIndex: Int {
        let spaces = spaceMonitor.screenSpaces
        if let selectedSpaceID, let index = spaces.firstIndex(where: { $0.id == selectedSpaceID }) {
            return index
        }
        return 0
    }

    /// One selected-display stage (8) and the connected-displays rail (4).
    private var displayWorkspace: some View {
        let spaces = spaceMonitor.screenSpaces
        let index = selectedSpaceIndex
        let space = spaces[index]
        let canMirror = index > 0
            && configStore.configs[space.spaceKey] == nil
            && configStore.configs[spaces[0].spaceKey] != nil
        return HStack(alignment: .top, spacing: 0) {
            stageColumn(space: space, index: index, canMirror: canMirror)
            displayRail(spaces: spaces, selectedIndex: index)
                .frame(width: 340)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func stageColumn(space: ScreenSpace, index: Int, canMirror: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
                if !preferences.hasDismissedDisplaysTip {
                    displaysTipStrip
                }
                ScreenCardView(
                    space: space,
                    configStore: configStore,
                    spaceMonitor: spaceMonitor,
                    displayIndex: index + 1,
                    isPrimaryDisplay: index == 0,
                    canMirrorPrimary: canMirror,
                    onMirrorPrimary: { mirrorFirstDisplay(onto: space) }
                )
                metricsFooter
            }
            .padding(LivelyBrand.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LivelyBrand.surfaceContainerLowest)
    }

    private func displayRail(spaces: [ScreenSpace], selectedIndex: Int) -> some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
                        HStack {
                            Text("Connected Displays")
                                .font(LivelyBrand.Typography.title)
                                .foregroundStyle(LivelyBrand.onSurface)
                            Spacer()
                            Text("\(spaces.count) active")
                                .font(LivelyBrand.Typography.labelSm)
                                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                        }
                        ForEach(Array(spaces.enumerated()), id: \.element.id) { index, space in
                            displayRow(space: space, index: index, selected: index == selectedIndex)
                        }
                    }

                    Spacer(minLength: LivelyBrand.Spacing.lg)

                    quickAssign(to: spaces[selectedIndex])
                }
                .padding(LivelyBrand.Spacing.lg)
                .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .top)
            }
            .scrollIndicators(.hidden)
        }
        .frame(maxHeight: .infinity)
        .background(LivelyBrand.surfaceContainerLow)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(width: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Displays and Quick Assign")
    }

    private func displaySubtitle(for space: ScreenSpace) -> String {
        let screen = space.screen
        let scale = screen.backingScaleFactor
        let width = Int((screen.frame.width * scale).rounded())
        let height = Int((screen.frame.height * scale).rounded())
        let pixels = "\(width)×\(height)"
        guard let wallpaper = configStore.configs[space.spaceKey]?.dynamicWallpaper else {
            return "Unassigned · \(pixels)"
        }
        let source = wallpaper.staticURL ?? wallpaper.lightURL ?? wallpaper.darkURL
        let name = source.flatMap { WallpaperLibraryManager.shared.item(matching: $0)?.name }
            ?? source?.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " ") ?? "Assigned"
        return "\(name) · \(pixels)"
    }

    @ViewBuilder
    private func displayThumb(for space: ScreenSpace) -> some View {
        if let url = configStore.resolvedURL(for: space.spaceKey, appearance: nil) {
            VideoThumbnailView(url: url, height: 40, cornerRadius: LivelyBrand.Radius.sm, showLabels: false)
                .frame(width: 64, height: 40)
                .clipped()
        } else {
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                .fill(LivelyBrand.surfaceContainer)
                .overlay {
                    PhIcon(systemName: "display", size: 18)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .strokeBorder(LivelyBrand.outlineVariant, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                }
        }
    }

    private func displayRow(space: ScreenSpace, index: Int, selected: Bool) -> some View {
        Button {
            selectedSpaceID = space.id
        } label: {
            HStack(spacing: LivelyBrand.Spacing.md) {
                displayThumb(for: space)
                    .frame(width: 64, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(space.displayName)
                        .font(LivelyBrand.Typography.label)
                        .foregroundStyle(LivelyBrand.onSurface)
                        .lineLimit(1)
                    Text(displaySubtitle(for: space))
                        .font(LivelyBrand.Typography.bodySm)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                        .lineLimit(1)
                }
                Spacer(minLength: LivelyBrand.Spacing.xs)
                Circle()
                    .fill(configStore.configs[space.spaceKey] == nil ? LivelyBrand.outlineVariant : LivelyBrand.primary)
                    .frame(width: 8, height: 8)
            }
            .padding(LivelyBrand.Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                    .fill(LivelyBrand.surfaceContainerLowest)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                    .strokeBorder(selected ? LivelyBrand.onSurface : LivelyBrand.outlineVariant, lineWidth: selected ? 2 : 1)
            )
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Display \(index + 1), \(space.displayName)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func quickAssign(to space: ScreenSpace) -> some View {
        let items = WallpaperLibraryManager.shared.items
        return VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
            HStack {
                Text("Quick Assign")
                    .font(LivelyBrand.Typography.title)
                    .foregroundStyle(LivelyBrand.onSurface)
                Spacer()
                Button("Library") {
                    NotificationCenter.default.post(
                        name: .livelyOpenWorkspace,
                        object: nil,
                        userInfo: ["tab": LivelyTab.library.rawValue]
                    )
                }
                .buttonStyle(.plain)
                .font(LivelyBrand.Typography.labelSm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .frame(minHeight: LivelyBrand.Spacing.controlMin)
                .accessibilityLabel("Library")
            }
            if !items.isEmpty {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: LivelyBrand.Spacing.sm),
                        GridItem(.flexible(), spacing: LivelyBrand.Spacing.sm)
                    ],
                    spacing: LivelyBrand.Spacing.sm
                ) {
                    ForEach(items) { item in
                        Button {
                            assignLibraryItem(item, to: space)
                        } label: {
                            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                                if let url = WallpaperLibraryManager.shared.resolvedURL(for: item) {
                                    VideoThumbnailView(url: url, height: 56, cornerRadius: LivelyBrand.Radius.sm, showLabels: false)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 56)
                                        .clipped()
                                } else {
                                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                                        .fill(LivelyBrand.surfaceContainer)
                                        .frame(height: 56)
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
                                RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                                    .fill(LivelyBrand.surfaceContainerLowest)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                                    .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                            )
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityLabel("Assign \(item.name)")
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

    private func assignLibraryItem(_ item: LibraryWallpaper, to space: ScreenSpace) {
        let library = WallpaperLibraryManager.shared
        guard let url = library.resolvedURL(for: item) else { return }
        var wallpaper = configStore.configs[space.spaceKey]?.dynamicWallpaper ?? DynamicWallpaper()
        wallpaper.mode = .staticVideo
        wallpaper.staticURL = url
        configStore.assign(dynamicWallpaper: wallpaper, toSpaceKey: space.spaceKey)
    }

    private func mirrorFirstDisplay(onto space: ScreenSpace) {
        guard let source = spaceMonitor.screenSpaces.first,
              let wallpaper = configStore.configs[source.spaceKey]?.dynamicWallpaper else { return }
        configStore.assign(dynamicWallpaper: wallpaper, toSpaceKey: space.spaceKey)
    }

    private var emptyDisplaysView: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            Text("No displays detected")
                .font(LivelyBrand.Typography.body.weight(.semibold))
                .foregroundStyle(LivelyBrand.foreground)
            Text("Connect a monitor or enable Screen Recording for Lively so Spaces and displays can be detected.")
                .font(LivelyBrand.Typography.caption)
                .foregroundStyle(LivelyBrand.mutedForeground)
                .fixedSize(horizontal: false, vertical: true)

            openScreenRecordingSettingsButton
        }
        .padding(LivelyBrand.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .fill(LivelyBrand.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
    }

    private var detectingView: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            HStack(spacing: LivelyBrand.Spacing.md) {
                BreathingDotsView()
                Text("Detecting displays\u{2026}")
                    .font(LivelyBrand.Typography.body)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
            }
            Text("If this takes more than a few seconds, grant Screen Recording to Lively in System Settings.")
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
            openScreenRecordingSettingsButton
        }
        .padding(LivelyBrand.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .fill(LivelyBrand.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    private var openScreenRecordingSettingsButton: some View {
        LivelySecondaryButton(title: "Open Screen Recording Settings") {
            openScreenRecordingPrivacySettings()
        }
        .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
        .accessibilityHint("Opens System Settings to the Screen Recording privacy pane")
    }

    private func openScreenRecordingPrivacySettings() {
        // macOS Privacy & Security → Screen Recording
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Library/PreferencePanes/Security.prefPane"))
        }
    }

    @ViewBuilder
    private var metricsFooter: some View {
        let target = AppMetrics.shared.daysWithWallpaperActive
        if target > 0 {
            VStack(spacing: LivelyBrand.Spacing.tiny) {
                HStack(spacing: LivelyBrand.Spacing.xs) {
                    Text("Active")
                        .font(LivelyBrand.Typography.caption)
                        .foregroundStyle(LivelyBrand.mutedForeground)
                    Text("\(displayedDays)")
                        .font(LivelyBrand.Typography.mono)
                        .foregroundStyle(LivelyBrand.onSurface)
                        .contentTransition(.numericText(value: Double(displayedDays)))
                        .monospacedDigit()
                    Text("days.")
                        .font(LivelyBrand.Typography.caption)
                        .foregroundStyle(LivelyBrand.mutedForeground)
                }
                Text("Counts days Lively was actively rendering.")
                    .font(LivelyBrand.Typography.footnote)
                    .foregroundStyle(LivelyBrand.mutedForeground.opacity(0.7))
                    .multilineTextAlignment(.center)
                Text("Stored only on this device. Never uploaded.")
                    .font(LivelyBrand.Typography.footnote)
                    .foregroundStyle(LivelyBrand.mutedForeground.opacity(0.7))
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Active \(target) days. Counts days Lively was actively rendering. Stored only on this device. Never uploaded.")
            .task {
                guard !reduceMotion else {
                    displayedDays = target
                    return
                }
                let steps = min(target, 20)
                let stepSize = max(1, target / steps)
                for i in 0...steps {
                    do {
                        try await Task.sleep(for: .milliseconds(40))
                        withAnimation(reduceMotion ? nil : LivelyBrand.Motion.fast) {
                            displayedDays = (i == steps) ? target : min(i * stepSize, target)
                        }
                    } catch {
                        break
                    }
                }
            }
        }
    }
}
