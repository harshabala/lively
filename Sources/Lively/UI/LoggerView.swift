import SwiftUI
import AppKit
import UniformTypeIdentifiers

public struct LoggerView: View {
    /// When true, shows the full always-visible logs table used in Settings → Logs.
    public var embeddedInSettings: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var logStore = LogStore.shared
    @ViewState private var isExpanded = false
    @ViewState private var isCopied = false
    @ViewState private var filter: LogFilter = .all

    public init(embeddedInSettings: Bool = false) {
        self.embeddedInSettings = embeddedInSettings
    }

    private enum LogFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case warnings = "Warnings"
        case errors = "Errors"

        var id: String { rawValue }

        func includes(_ level: LogLevel) -> Bool {
            switch self {
            case .all: return true
            case .warnings: return level == .warning
            case .errors: return level == .error
            }
        }
    }

    public var body: some View {
        if embeddedInSettings {
            settingsLogs
        } else {
            compactLogs
        }
    }

    private var visibleEntries: [LogEntry] {
        logStore.entries.filter { filter.includes($0.level) }
    }

    // MARK: - Settings pane

    private var settingsLogs: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: LivelyBrand.Spacing.md) {
                    titleAndFilter
                    Spacer(minLength: LivelyBrand.Spacing.sm)
                    actionButtons
                }
                VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
                    titleAndFilter
                    actionButtons
                }
            }

            logStream
        }
        .padding(LivelyBrand.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LivelyBrand.surfaceContainerLowest)
        .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .animation(reduceMotion ? nil : LivelyBrand.Motion.fast, value: isCopied)
        .animation(reduceMotion ? nil : LivelyBrand.Motion.fast, value: filter)
    }

    private var titleAndFilter: some View {
        HStack(spacing: LivelyBrand.Spacing.md) {
            Text("Engine & Playback Logs")
                .font(LivelyBrand.Typography.title)
                .foregroundStyle(LivelyBrand.onSurface)
                .lineLimit(1)
            filterControl
        }
    }

    private var filterControl: some View {
        HStack(spacing: 0) {
            ForEach(LogFilter.allCases) { item in
                let isSelected = filter == item
                Button {
                    filter = item
                } label: {
                    Text(item.rawValue)
                        .font(LivelyBrand.Typography.labelSm)
                        .foregroundStyle(isSelected ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
                        .padding(.horizontal, LivelyBrand.Spacing.md)
                        .frame(minHeight: LivelyBrand.Spacing.controlMin)
                        .background(
                            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                                .fill(isSelected ? segmentSelectedFill : Color.clear)
                        )
                }
                .buttonStyle(PressScaleButtonStyle())
                .focusEffectDisabled()
                .accessibilityLabel(item.rawValue)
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
        .accessibilityLabel("Log severity")
    }

    private var segmentSelectedFill: Color {
        colorScheme == .dark ? LivelyBrand.surfaceContainerHighest : LivelyBrand.surfaceContainerLowest
    }

    private var actionButtons: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            quietButton(isCopied ? "Copied" : "Copy Logs", systemImage: isCopied ? "checkmark" : "doc.on.doc") {
                copyLogs()
            }
            .disabled(logStore.entries.isEmpty)
            .accessibilityLabel(isCopied ? "Logs copied" : "Copy logs")

            quietButton("Save Logs...", systemImage: "arrow.down.to.line") {
                downloadLogs()
            }
            .disabled(logStore.entries.isEmpty)
            .accessibilityLabel("Save logs")

            Button {
                logStore.clear()
            } label: {
                Text("Clear")
                    .font(LivelyBrand.Typography.labelSm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .padding(.horizontal, LivelyBrand.Spacing.md)
                    .frame(height: LivelyBrand.Spacing.controlMin)
            }
            .buttonStyle(PressScaleButtonStyle())
            .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
            .disabled(logStore.entries.isEmpty)
            .accessibilityLabel("Clear logs")
        }
    }

    @ViewBuilder
    private var logStream: some View {
        if logStore.entries.isEmpty {
            emptyState
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                        if visibleEntries.isEmpty {
                            Text(emptyFilterMessage)
                                .font(LivelyBrand.Typography.bodySm)
                                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(LivelyBrand.Spacing.sm)
                        } else {
                            ForEach(visibleEntries) { entry in
                                logRow(entry)
                                    .id(entry.id)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(LivelyBrand.Spacing.md)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                        .fill(LivelyBrand.surfaceContainerLow)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                        .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                )
                .onChange(of: logStore.entries.count) { _, _ in
                    if let last = visibleEntries.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
                .onAppear {
                    if let last = visibleEntries.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
    }

    private var emptyFilterMessage: String {
        switch filter {
        case .all: return "No diagnostic logs recorded yet."
        case .warnings: return "No warnings in the current log."
        case .errors: return "No errors in the current log."
        }
    }

    private var emptyState: some View {
        Text("No diagnostic logs recorded yet. Playback events appear here automatically.")
            .font(LivelyBrand.Typography.bodySm)
            .foregroundStyle(LivelyBrand.onSurfaceVariant)
            .frame(maxWidth: .infinity, minHeight: LivelyBrand.Spacing.controlMin, alignment: .leading)
            .padding(LivelyBrand.Spacing.lg)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                    .fill(LivelyBrand.surfaceContainerLow)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                    .strokeBorder(LivelyBrand.outline, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            )
            .accessibilityElement(children: .combine)
    }

    private func logRow(_ entry: LogEntry) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: LivelyBrand.Spacing.sm) {
            Text("[\(Self.clock.string(from: entry.timestamp))]")
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .frame(width: 78, alignment: .leading)
            Text(levelLabel(entry.level))
                .foregroundStyle(levelColor(entry.level))
                .frame(width: 44, alignment: .leading)
            Text(entry.message)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(LivelyBrand.Typography.mono)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(levelLabel(entry.level)): \(entry.message), \(Self.clock.string(from: entry.timestamp))")
    }

    private func levelLabel(_ level: LogLevel) -> String {
        switch level {
        case .info: return "INFO"
        case .warning: return "WARN"
        case .error: return "ERR"
        case .debug: return "DBG"
        }
    }

    private func levelColor(_ level: LogLevel) -> Color {
        switch level {
        case .error: return LivelyBrand.error
        case .warning: return LivelyBrand.tertiary
        case .info: return LivelyBrand.onSurface
        case .debug: return LivelyBrand.onSurfaceVariant
        }
    }

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    private func quietButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: LivelyBrand.Spacing.xs) {
                PhIcon(systemName: systemImage, size: 16)
                    .accessibilityHidden(true)
                Text(title)
                    .font(LivelyBrand.Typography.labelSm)
                    .lineLimit(1)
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
        .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
    }

    // MARK: - Compact

    private var compactLogs: some View {
        VStack(spacing: 0) {
            HStack {
                Text("View and copy application logs for troubleshooting.")
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                Spacer(minLength: LivelyBrand.Spacing.sm)
                Button {
                    isExpanded.toggle()
                } label: {
                    HStack(spacing: LivelyBrand.Spacing.xs) {
                        Text(isExpanded ? "Hide Logs" : "View Logs")
                            .font(LivelyBrand.Typography.labelSm)
                        PhIcon(systemName: isExpanded ? "chevron.up" : "chevron.down", size: 16)
                            .accessibilityHidden(true)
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
                .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
            }

            if isExpanded {
                settingsLogs
                    .padding(.top, LivelyBrand.Spacing.sm)
                    .frame(height: 280)
            }
        }
        .animation(reduceMotion ? nil : LivelyBrand.Motion.normal, value: isExpanded)
    }

    // MARK: - Actions

    private func copyLogs() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(diagnosticsText(), forType: .string)
        isCopied = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            isCopied = false
        }
    }

    private func downloadLogs() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = "lively-logs-\(dateStamp()).txt"
        panel.canCreateDirectories = true
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try diagnosticsText().write(to: url, atomically: true, encoding: .utf8)
                LivelyLogger.config.info("Exported diagnostics report")
            } catch {
                LivelyLogger.config.error("Failed to export logs: \(error.localizedDescription)")
            }
        }
    }

    /// Redacted support report (versions, display count, preferences, recent log).
    private func diagnosticsText() -> String {
        let prefs = AppPreferences.shared
        return logStore.diagnosticsReport(
            displayCount: NSScreen.screens.count,
            preferences: [
                "pauseOnBattery": String(prefs.pauseOnBattery),
                "batteryPauseThreshold": String(Int(prefs.batteryPauseThreshold)),
                "playbackQuality": prefs.playbackQuality.rawValue,
                "loopBehavior": prefs.loopBehavior.rawValue,
                "hardwareDecoding": String(prefs.hardwareDecoding),
                "maxResolution": prefs.maxResolution.rawValue,
                "checkForUpdates": String(prefs.checkForUpdates),
            ]
        )
    }

    private func dateStamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }
}
