import SwiftUI
import ServiceManagement
import AppKit

// MARK: - Settings section

public enum SettingsSection: String, CaseIterable, Identifiable, Hashable {
    case general
    case playback
    case screenSetup
    case logs
    case about

    public var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .playback: return "Playback"
        case .screenSetup: return "Screen Setup"
        case .logs: return "Logs"
        case .about: return "About"
        }
    }

    var subtitle: String {
        switch self {
        case .general: return "Configure how Lively behaves on your Mac."
        case .playback: return "Balance visual quality against CPU and battery usage."
        case .screenSetup: return "Assign and preview wallpapers across your displays."
        case .logs: return "View and export application logs."
        case .about: return "Version info and project links."
        }
    }

    var systemImage: String {
        switch self {
        case .general: return "gearshape"
        case .playback: return "play.circle"
        case .screenSetup: return "rectangle.3.group"
        case .logs: return "doc.text"
        case .about: return "info.circle"
        }
    }
}

// MARK: - PreferencesView

public struct PreferencesView: View {
    @ObservedObject public var spaceMonitor: SpaceMonitor
    public let configStore: ConfigStore
    @Binding var section: SettingsSection
    var onOpenDisplays: () -> Void

    @ObservedObject private var preferences = AppPreferences.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @ViewState private var showResetConfirm = false
    @ViewState private var configErrorMessage: String?
    @ViewState private var launchAtLoginError: String?

    public init(
        spaceMonitor: SpaceMonitor,
        configStore: ConfigStore,
        section: Binding<SettingsSection>,
        onOpenDisplays: @escaping () -> Void
    ) {
        self.spaceMonitor = spaceMonitor
        self.configStore = configStore
        self._section = section
        self.onOpenDisplays = onOpenDisplays
    }

    public var body: some View {
        VStack(spacing: 0) {
            settingsHeader

            ScrollView {
                VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
                    if let configErrorMessage {
                        errorBanner(configErrorMessage)
                    }
                    pane
                }
                .padding(LivelyBrand.Spacing.lg)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .scrollIndicators(.hidden)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(LivelyBrand.surfaceContainerLow)
        .foregroundStyle(LivelyBrand.onSurface)
        .overlay { if showResetConfirm { resetConfirmation } }
        .onReceive(configStore.errors) { error in
            configErrorMessage = message(for: error)
            if let configErrorMessage {
                AccessibilityNotification.Announcement(configErrorMessage).post()
            }
        }
        .onChange(of: launchAtLoginError) { _, newValue in
            if let newValue {
                AccessibilityNotification.Announcement(newValue).post()
            }
        }
    }

    // MARK: - Header and category tabs

    /// Category shown by the underline tabs. Screen Setup stays reachable from General
    /// and still renders on its own when `section` is `.screenSetup`.
    private enum SettingsTab: Hashable {
        case general
        case playback
        case logsAbout

        var title: String {
            switch self {
            case .general: return "General"
            case .playback: return "Playback"
            case .logsAbout: return "Logs & About"
            }
        }
    }

    private var selectedTab: SettingsTab? {
        switch section {
        case .general: return .general
        case .playback: return .playback
        case .logs, .about: return .logsAbout
        case .screenSetup: return nil
        }
    }

    private var settingsHeader: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Settings & Details")
                    .font(LivelyBrand.Typography.headlineMd)
                    .foregroundStyle(LivelyBrand.onSurface)
                Text("Manage startup, battery-friendly playback, and app details.")
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: LivelyBrand.Spacing.lg) {
                categoryTab(.general) { section = .general }
                categoryTab(.playback) { section = .playback }
                categoryTab(.logsAbout) { section = .logs }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Settings categories")
        }
        .padding(.horizontal, LivelyBrand.Spacing.lg)
        .padding(.top, LivelyBrand.Spacing.md)
        .padding(.bottom, LivelyBrand.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LivelyBrand.surfaceContainerLowest)
        .background(alignment: .bottom) {
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
    }

    private func categoryTab(_ tab: SettingsTab, select: @escaping () -> Void) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            withAnimation(reduceMotion ? nil : LivelyBrand.Motion.fast) {
                select()
            }
        } label: {
            Text(tab.title)
                .font(LivelyBrand.Typography.labelMd)
                .foregroundStyle(isSelected ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
                .frame(minHeight: LivelyBrand.Spacing.controlMin, alignment: .bottom)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .focusEffectDisabled()
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var pane: some View {
        switch section {
        case .general:
            generalPane
                .transition(.opacity)
        case .playback:
            playbackPane
                .transition(.opacity)
        case .screenSetup:
            screenSetupPane
                .transition(.opacity)
        case .logs, .about:
            logsAndAboutPane
                .transition(.opacity)
        }
    }

    // MARK: General

    private var generalPane: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            screenSetupBlock

            tonalSection {
                toggleRow(
                    title: "Launch at Login",
                    subtitle: "Start Lively automatically when you sign in to macOS.",
                    isOn: launchAtLoginBinding
                )
                rowDivider()
                toggleRow(
                    title: "Start Minimized",
                    subtitle: "Open quietly in the menu bar without showing this window on launch.",
                    isOn: $preferences.startMinimized
                )
                rowDivider()
                toggleRow(
                    title: "Menu Bar Only Mode",
                    subtitle: "Keep Lively out of the Dock and Command-Tab switcher.",
                    isOn: $preferences.menuBarOnly
                )
                rowDivider()
                labeledControl(
                    title: "Appearance",
                    subtitle: "Match macOS system appearance or force Light or Dark."
                ) {
                    segmentedControl(
                        selection: $preferences.appearance,
                        options: AppPreferences.AppAppearance.allCases.map { ($0, $0.displayName) },
                        label: "Appearance"
                    )
                }
                rowDivider()
                toggleRow(
                    title: "Automatic Updates",
                    subtitle: "Check GitHub releases in the background once a day.",
                    isOn: $preferences.checkForUpdates
                )
            }

            if let launchAtLoginError {
                Text(launchAtLoginError)
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.error)
                    .fixedSize(horizontal: false, vertical: true)
            }

            tonalSection {
                HStack(alignment: .center, spacing: LivelyBrand.Spacing.lg) {
                    VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                        Text("Reset Application Data")
                            .font(LivelyBrand.Typography.label)
                            .foregroundStyle(LivelyBrand.onSurface)
                        Text("Clear display assignments, Library copies, and preferences. Original video files are not deleted.")
                            .font(LivelyBrand.Typography.bodySm)
                            .foregroundStyle(LivelyBrand.onSurfaceVariant)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: LivelyBrand.Spacing.sm)
                    quietButton("Reset Data", isDestructive: true) {
                        showResetConfirm = true
                    }
                    .accessibilityLabel("Reset data")
                    .accessibilityHint("Removes wallpaper assignments, Library copies, and preferences")
                }
                .padding(.horizontal, LivelyBrand.Spacing.lg)
                .padding(.vertical, LivelyBrand.Spacing.md)
            }
        }
    }

    private var resetConfirmation: some View {
        ZStack {
            Color.black.opacity(0.28)
                .onTapGesture { showResetConfirm = false }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
                HStack(alignment: .top, spacing: LivelyBrand.Spacing.md) {
                    PhIcon(systemName: "exclamationmark.circle", size: 20)
                        .foregroundStyle(LivelyBrand.error)
                        .frame(width: 36, height: 36)
                        .background(LivelyBrand.errorContainer, in: RoundedRectangle(cornerRadius: LivelyBrand.Radius.md))
                    VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                        Text("Reset Data?")
                            .font(LivelyBrand.Typography.title)
                        Text("This clears all display assignments, Library copies, and playback preferences. Your original video files will not be deleted.")
                            .font(LivelyBrand.Typography.bodySm)
                            .foregroundStyle(LivelyBrand.onSurfaceVariant)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack {
                    Text("Items to clear")
                        .font(LivelyBrand.Typography.bodySm)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    Spacer()
                    Text("\(spaceMonitor.screenSpaces.count) displays \u{00B7} \(WallpaperLibraryManager.shared.items.count) library entries")
                        .font(LivelyBrand.Typography.mono)
                }
                .padding(LivelyBrand.Spacing.sm)
                .background(LivelyBrand.surfaceContainerLow, in: RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
                HStack(spacing: LivelyBrand.Spacing.sm) {
                    Spacer()
                    quietButton("Cancel") { showResetConfirm = false }
                        .keyboardShortcut(.cancelAction)
                    Button {
                        configStore.clearAllData()
                        WallpaperLibraryManager.shared.reload()
                        preferences.resetToDefaults()
                        showResetConfirm = false
                    } label: {
                        Text("Reset Data")
                            .font(LivelyBrand.Typography.labelSm)
                            .foregroundStyle(LivelyBrand.onPrimary)
                            .padding(.horizontal, LivelyBrand.Spacing.md)
                            .frame(height: LivelyBrand.Spacing.controlMin)
                            .background(LivelyBrand.error, in: RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
            .padding(LivelyBrand.Spacing.lg)
            .frame(width: 360)
            .background(LivelyBrand.surfaceContainerLowest, in: RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
            .shadow(color: LivelyBrand.Shadow.color, radius: LivelyBrand.Shadow.radius, y: LivelyBrand.Shadow.y)
            .accessibilityAddTraits(.isModal)
        }
    }

    // MARK: Playback

    private var playbackPane: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            tonalSection {
                batterySaverBlock
                rowDivider()
                labeledControl(
                    title: "Playback Quality",
                    subtitle: "Balance visual sharpness against GPU and battery efficiency."
                ) {
                    segmentedControl(
                        selection: $preferences.playbackQuality,
                        options: AppPreferences.PlaybackQuality.allCases.map { ($0, $0.displayName) },
                        label: "Playback Quality"
                    )
                }
                rowDivider()
                labeledControl(
                    title: "Loop",
                    subtitle: "Repeat seamlessly or freeze on the final frame after playing once."
                ) {
                    segmentedControl(
                        selection: $preferences.loopBehavior,
                        options: AppPreferences.LoopBehavior.allCases.map { ($0, $0.displayName) },
                        label: "Loop"
                    )
                }
                rowDivider()
                toggleRow(
                    title: "Hardware Decoding",
                    subtitle: "Use the Apple Silicon Media Engine for low-power HEVC and ProRes playback.",
                    isOn: $preferences.hardwareDecoding
                )
                rowDivider()
                labeledControl(
                    title: "Max Resolution",
                    subtitle: "Cap decoded video resolution across external and Retina displays."
                ) {
                    segmentedControl(
                        selection: $preferences.maxResolution,
                        options: AppPreferences.MaxResolution.allCases.map { ($0, $0.displayName) },
                        label: "Max Resolution"
                    )
                }
                rowDivider()
                toggleRow(
                    title: "Pause During Fullscreen Apps",
                    subtitle: "Suspend desktop rendering when another app covers the screen.",
                    isOn: $preferences.pauseDuringFullscreen
                )
                rowDivider()
                toggleRow(
                    title: "Pause When Display Sleeps",
                    subtitle: "Stop hardware video decoding when displays lock or sleep.",
                    isOn: $preferences.pauseWhenDisplaySleeps
                )
                rowDivider()
                labeledControl(
                    title: "Frame Rate on Battery",
                    subtitle: "Cap faster videos when unplugged. Slower videos don't change."
                ) {
                    segmentedControl(
                        selection: $preferences.batteryFrameRate,
                        options: AppPreferences.BatteryFrameRate.allCases.map { ($0, $0.displayName) },
                        label: "Frame Rate on Battery"
                    )
                }
            }
        }
    }

    private var batteryPercent: Int {
        Int(preferences.batteryPauseThreshold.rounded())
    }

    private var batterySaverBlock: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            HStack(alignment: .center, spacing: LivelyBrand.Spacing.lg) {
                VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                    Text("Pause on Low Battery")
                        .font(LivelyBrand.Typography.label)
                        .foregroundStyle(LivelyBrand.onSurface)
                        .accessibilityHidden(true)
                    Text("Automatically pause video loops when battery drops below \(batteryPercent)%.")
                        .font(LivelyBrand.Typography.bodySm)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityHidden(true)
                }
                Spacer(minLength: LivelyBrand.Spacing.sm)
                Toggle("Pause on Low Battery", isOn: $preferences.pauseOnBattery)
                    .toggleStyle(LivelySwitchStyle())
                    .labelsHidden()
                    .accessibilityHint("Automatically pause video loops when battery drops below \(batteryPercent) percent.")
            }

            HStack(spacing: LivelyBrand.Spacing.lg) {
                HStack(spacing: LivelyBrand.Spacing.sm) {
                    PhIcon(systemName: "battery-low", size: 16)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                        .accessibilityHidden(true)
                    Text("Pause below")
                        .font(LivelyBrand.Typography.labelMd)
                        .foregroundStyle(LivelyBrand.onSurface)
                }
                .layoutPriority(1)

                HStack(spacing: LivelyBrand.Spacing.md) {
                    thresholdBound(AppPreferences.batteryThresholdRange.lowerBound)
                    Slider(
                        value: $preferences.batteryPauseThreshold,
                        in: AppPreferences.batteryThresholdRange,
                        step: 5
                    )
                    .tint(LivelyBrand.primary)
                    .disabled(!preferences.pauseOnBattery)
                    .accessibilityLabel("Battery pause threshold")
                    .accessibilityValue("\(batteryPercent) percent")
                    thresholdBound(AppPreferences.batteryThresholdRange.upperBound)
                }
                .frame(maxWidth: 360)

                Text("\(batteryPercent)%")
                    .font(LivelyBrand.Typography.mono)
                    .foregroundStyle(LivelyBrand.onSurface)
                    .monospacedDigit()
                    .padding(.horizontal, LivelyBrand.Spacing.sm)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                            .fill(LivelyBrand.surfaceContainer)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                            .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                    )
                    .accessibilityLabel("Pause below \(batteryPercent) percent")
            }
            .padding(.leading, LivelyBrand.Spacing.md)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(LivelyBrand.outlineVariant)
                    .frame(width: 2)
                    .accessibilityHidden(true)
            }
            .opacity(preferences.pauseOnBattery ? 1 : 0.5)
            .accessibilityHidden(!preferences.pauseOnBattery)

            if !preferences.pauseOnBattery {
                Text("Lively still pauses at \(Int(AppPreferences.forcedBatteryPausePercent))% or below on battery.")
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
            }
        }
        .padding(.horizontal, LivelyBrand.Spacing.lg)
        .padding(.vertical, LivelyBrand.Spacing.md)
    }

    private func thresholdBound(_ value: Double) -> some View {
        Text("\(Int(value))%")
            .font(LivelyBrand.Typography.mono)
            .foregroundStyle(LivelyBrand.onSurfaceVariant)
            .monospacedDigit()
            .accessibilityHidden(true)
    }

    // MARK: Screen Setup

    private var screenSetupPane: some View {
        screenSetupBlock
    }

    private var screenSetupBlock: some View {
        ScreenSetupPreviewView(
            spaceMonitor: spaceMonitor,
            configStore: configStore,
            onManageDisplay: onOpenDisplays
        )
    }

    // MARK: Logs & About

    private var logsAndAboutPane: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            AboutView()
            LoggerView(embeddedInSettings: true)
                .frame(minHeight: 220)
        }
    }

    // MARK: - Rows

    private func tonalSection<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .background(LivelyBrand.surfaceContainerLowest)
        .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    private func rowDivider() -> some View {
        Rectangle()
            .fill(LivelyBrand.outlineVariant)
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private func toggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: LivelyBrand.Spacing.lg) {
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                Text(title)
                    .font(LivelyBrand.Typography.label)
                    .foregroundStyle(LivelyBrand.onSurface)
                    .accessibilityHidden(true)
                Text(subtitle)
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: LivelyBrand.Spacing.sm)
            Toggle(title, isOn: isOn)
                .toggleStyle(LivelySwitchStyle())
                .labelsHidden()
                .accessibilityLabel(title)
                .accessibilityHint(subtitle)
        }
        .padding(.horizontal, LivelyBrand.Spacing.lg)
        .padding(.vertical, LivelyBrand.Spacing.md)
        .accessibilityElement(children: .contain)
    }

    private func labeledControl<Control: View>(
        title: String,
        subtitle: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: LivelyBrand.Spacing.lg) {
                rowCopy(title: title, subtitle: subtitle)
                Spacer(minLength: LivelyBrand.Spacing.sm)
                control()
            }
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
                rowCopy(title: title, subtitle: subtitle)
                control()
            }
        }
        .padding(.horizontal, LivelyBrand.Spacing.lg)
        .padding(.vertical, LivelyBrand.Spacing.md)
    }

    private func rowCopy(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
            Text(title)
                .font(LivelyBrand.Typography.label)
                .foregroundStyle(LivelyBrand.onSurface)
            Text(subtitle)
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func segmentedControl<T: Hashable>(
        selection: Binding<T>,
        options: [(T, String)],
        label: String
    ) -> some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { value, name in
                let isSelected = selection.wrappedValue == value
                Button {
                    selection.wrappedValue = value
                } label: {
                    Text(name)
                        .font(LivelyBrand.Typography.labelSm)
                        .foregroundStyle(isSelected ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
                        .lineLimit(1)
                        .padding(.horizontal, LivelyBrand.Spacing.md)
                        .frame(minHeight: LivelyBrand.Spacing.controlMin)
                        .background(
                            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                                .fill(isSelected ? segmentSelectedFill : Color.clear)
                        )
                }
                .buttonStyle(PressScaleButtonStyle())
                .focusEffectDisabled()
                .accessibilityLabel(name)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                .fill(LivelyBrand.surfaceContainer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private var segmentSelectedFill: Color {
        colorScheme == .dark ? LivelyBrand.surfaceContainerHighest : LivelyBrand.surfaceContainerLowest
    }

    private func quietButton(
        _ title: String,
        isDestructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(LivelyBrand.Typography.labelSm)
                .foregroundStyle(isDestructive ? LivelyBrand.error : LivelyBrand.onSurface)
                .padding(.horizontal, LivelyBrand.Spacing.md)
                .frame(height: LivelyBrand.Spacing.controlMin)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .fill(isDestructive ? LivelyBrand.surfaceContainerLowest : LivelyBrand.surfaceContainerLow)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                )
        }
        .buttonStyle(PressScaleButtonStyle())
        .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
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
        }
        .padding(LivelyBrand.Spacing.md)
        .frame(maxWidth: .infinity, minHeight: LivelyBrand.Spacing.controlMin, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.md)
                .fill(LivelyBrand.errorContainer)
        )
        .accessibilityElement(children: .combine)
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { SMAppService.mainApp.status == .enabled },
            set: { newValue in
                launchAtLoginError = nil
                do {
                    if newValue {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                } catch {
                    launchAtLoginError = "Launch at login could not be updated. The app may need to be signed for distribution."
                    LivelyLogger.config.error("Launch at login failed: \(error.localizedDescription)")
                }
            }
        )
    }

    private func message(for error: ConfigStore.Error) -> String {
        switch error {
        case .persistFailed:
            return "Could not save settings. Check disk space and try again."
        case .loadFailed:
            return "Could not load saved settings. Starting fresh."
        case .bookmarkRefreshFailed, .bookmarkCreationFailed:
            return "Could not access a video file. Re-select it in Displays."
        case .directoryCreationFailed:
            return "Could not create the Lively data folder."
        }
    }
}

/// 40×24 switch. On track is primary with a white knob; off track is surfaceContainerHighest.
private struct LivelySwitchStyle: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Capsule()
            .fill(on ? LivelyBrand.primary : LivelyBrand.surfaceContainerHighest)
            .overlay(
                Capsule()
                    .strokeBorder(on ? Color.clear : LivelyBrand.outlineVariant, lineWidth: 1)
            )
            .frame(width: 40, height: 24)
            .overlay(alignment: .leading) {
                Circle()
                    .fill(LivelyBrand.onPrimary)
                    .frame(width: 16, height: 16)
                    .padding(4)
                    .offset(x: on ? 16 : 0)
            }
            .frame(minWidth: 40, minHeight: LivelyBrand.Spacing.controlMin)
            .contentShape(Rectangle())
            .animation(reduceMotion ? nil : LivelyBrand.Motion.fast, value: on)
            .onTapGesture {
                configuration.isOn.toggle()
            }
            .accessibilityAddTraits(.isButton)
    }
}
