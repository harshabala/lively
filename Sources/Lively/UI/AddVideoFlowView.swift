import SwiftUI
import AppKit
import UniformTypeIdentifiers
import AVFoundation
import CoreMedia

/// Three-step Add Video sheet: choose, preview, confirm, then import.
struct AddVideoFlowView: View {
    let spaceMonitor: SpaceMonitor
    let configStore: ConfigStore
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ViewState private var step: Step = .choose
    @ViewState private var sourceURL: URL?
    @ViewState private var summary: VideoFileSummary?
    @ViewState private var errorMessage: String?
    @ViewState private var isValidating = false
    @ViewState private var isImporting = false
    @ViewState private var isTargeted = false
    @ViewState private var validateGeneration = 0
    @ViewState private var mode: DynamicMode = .staticVideo
    @ViewState private var gravity: VideoGravity = .fill
    @ViewState private var assignTarget: AssignTarget = .libraryOnly
    @ViewState private var didPickTarget = false
    @ViewState private var screenList: [ScreenSpace] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
                Text("Add Video Wallpaper")
                    .font(LivelyBrand.Typography.headlineMd)
                    .foregroundStyle(LivelyBrand.onSurface)
                    .accessibilityAddTraits(.isHeader)
                stepTabs
            }
            .padding(.horizontal, LivelyBrand.Spacing.lg)
            .padding(.top, LivelyBrand.Spacing.lg)

            ScrollView {
                VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
                    stepContent
                    if let errorMessage {
                        errorBanner(errorMessage)
                    }
                }
                .padding(LivelyBrand.Spacing.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            footer
        }
        .frame(width: 600, height: 540)
        .background(LivelyBrand.surfaceContainerLowest)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .onAppear(perform: refreshScreens)
        .onReceive(spaceMonitor.$screenSpaces) { _ in refreshScreens() }
        .onExitCommand(perform: dismiss)
    }

    // MARK: - Steps

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .choose:
            chooseStep
                .transition(.opacity)
        case .preview:
            previewStep
                .transition(.opacity)
        case .confirm:
            confirmStep
                .transition(.opacity)
        }
    }

    private var chooseStep: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            dropZone
            if sourceURL != nil {
                chosenFileRow
            }
            Text("MP4, MOV, or M4V \u{00B7} Up to 5K \u{00B7} Copied to Lively Library on import")
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
        }
    }

    private var dropZone: some View {
        VStack(spacing: LivelyBrand.Spacing.md) {
            ZStack {
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.xl, style: .continuous)
                    .fill(LivelyBrand.surfaceContainerLowest)
                    .overlay(
                        RoundedRectangle(cornerRadius: LivelyBrand.Radius.xl, style: .continuous)
                            .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                    )
                if isValidating {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    PhIcon("file-video", size: 24)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                }
            }
            .frame(width: 48, height: 48)
            .accessibilityHidden(true)

            Text("Drop MP4, MOV, or M4V video here")
                .font(LivelyBrand.Typography.title)
                .foregroundStyle(LivelyBrand.onSurface)
                .multilineTextAlignment(.center)

            Button(action: chooseVideo) {
                HStack(spacing: LivelyBrand.Spacing.xs) {
                    PhIcon("folder-open", size: 16)
                    Text("Choose Video\u{2026}")
                        .font(LivelyBrand.Typography.labelMd)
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
                .contentShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
            }
            .buttonStyle(PressScaleButtonStyle())
            .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
            .disabled(isValidating || isImporting)
            .opacity(isValidating || isImporting ? 0.45 : 1)
            .accessibilityLabel(isValidating ? "Checking video" : "Choose Video")
        }
        .padding(LivelyBrand.Spacing.xxl)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .fill(isTargeted ? LivelyBrand.surfaceContainerHigh : LivelyBrand.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .strokeBorder(
                    isTargeted ? LivelyBrand.onSurface : LivelyBrand.outline,
                    style: StrokeStyle(lineWidth: 1, dash: isTargeted ? [] : [5, 4])
                )
        )
        .animation(reduceMotion ? nil : LivelyBrand.Motion.fast, value: isTargeted)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Drop a video, or choose a file")
        .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
            acceptDrop(providers)
        }
    }

    private var chosenFileRow: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            PhIcon("film-reel", size: 18)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .accessibilityHidden(true)
            Text(chosenName)
                .font(LivelyBrand.Typography.labelMd)
                .foregroundStyle(LivelyBrand.onSurface)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: LivelyBrand.Spacing.sm)
            if let detail = summary?.chooseLine, !detail.isEmpty {
                Text(detail)
                    .font(LivelyBrand.Typography.mono)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(.horizontal, LivelyBrand.Spacing.md)
        .padding(.vertical, LivelyBrand.Spacing.sm)
        .frame(minHeight: LivelyBrand.Spacing.controlMin)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .fill(LivelyBrand.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    private var previewStep: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            previewWell
            optionsCard
        }
    }

    @ViewBuilder
    private var previewWell: some View {
        if let sourceURL {
            Color.clear
                .aspectRatio(16 / 9, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .overlay {
                    GeometryReader { geo in
                        ZStack(alignment: .bottom) {
                            VideoThumbnailView(
                                url: sourceURL,
                                height: geo.size.height,
                                cornerRadius: 0,
                                showLabels: false
                            )
                            LinearGradient(
                                colors: [
                                    Color.black.opacity(0.70),
                                    Color.black.opacity(0.35),
                                    Color.clear
                                ],
                                startPoint: .bottom,
                                endPoint: .top
                            )
                            .frame(height: 72)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                            .allowsHitTesting(false)
                            HStack(spacing: LivelyBrand.Spacing.sm) {
                                Circle()
                                    .fill(LivelyBrand.primary)
                                    .frame(width: 8, height: 8)
                                Text(chosenName)
                                    .font(LivelyBrand.Typography.labelMd)
                                    .foregroundStyle(Color.white)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: LivelyBrand.Spacing.sm)
                                if let detail = summary?.previewLine, !detail.isEmpty {
                                    Text(detail)
                                        .font(LivelyBrand.Typography.mono)
                                        .foregroundStyle(Color.white.opacity(0.8))
                                        .lineLimit(1)
                                }
                            }
                            .padding(.horizontal, LivelyBrand.Spacing.md)
                            .padding(.vertical, LivelyBrand.Spacing.sm)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                        .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Preview of \(chosenName)")
        }
    }

    private var optionsCard: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
            HStack(alignment: .center, spacing: LivelyBrand.Spacing.md) {
                Text("Appearance")
                    .font(LivelyBrand.Typography.labelSm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                Spacer(minLength: LivelyBrand.Spacing.sm)
                AddFlowSegments(
                    selection: $mode,
                    options: [
                        Choice(value: DynamicMode.staticVideo, label: "Wallpaper"),
                        Choice(value: DynamicMode.appearance, label: "Light & Dark")
                    ],
                    accessibilityLabel: "Appearance"
                )
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: LivelyBrand.Spacing.md) {
                    assignControl
                    Spacer(minLength: LivelyBrand.Spacing.sm)
                    scaleControl
                }
                VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
                    assignControl
                    scaleControl
                }
            }
            .padding(.top, LivelyBrand.Spacing.sm)
            .overlay(alignment: .top) { hairline }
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

    private var assignControl: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            Text("Assign to")
                .font(LivelyBrand.Typography.labelSm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .fixedSize()
            AddFlowSegments(
                selection: targetBinding,
                options: assignOptions,
                accessibilityLabel: "Assign to"
            )
        }
    }

    private var scaleControl: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            Text("Scale")
                .font(LivelyBrand.Typography.labelSm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .fixedSize()
            AddFlowSegments(
                selection: $gravity,
                options: [
                    Choice(value: VideoGravity.fill, label: "Fill"),
                    Choice(value: VideoGravity.fit, label: "Fit"),
                    Choice(value: VideoGravity.stretch, label: "Stretch")
                ],
                accessibilityLabel: "Scale"
            )
        }
    }

    private var confirmStep: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            VStack(spacing: 0) {
                HStack(spacing: LivelyBrand.Spacing.md) {
                    if let sourceURL {
                        VideoThumbnailView(
                            url: sourceURL,
                            height: 48,
                            cornerRadius: LivelyBrand.Radius.md,
                            showLabels: false
                        )
                        .frame(width: 80, height: 48)
                        .overlay(
                            RoundedRectangle(cornerRadius: LivelyBrand.Radius.md, style: .continuous)
                                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                        )
                        .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: LivelyBrand.Spacing.tiny) {
                        Text(chosenName)
                            .font(LivelyBrand.Typography.title)
                            .foregroundStyle(LivelyBrand.onSurface)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        if let detail = summary?.confirmLine, !detail.isEmpty {
                            Text(detail)
                                .font(LivelyBrand.Typography.mono)
                                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(LivelyBrand.Spacing.md)
                .background(LivelyBrand.surfaceContainerLowest)

                hairline

                summaryRow("Appearance", value: modeLabel)
                hairline
                summaryRow("Assign to", value: assignLabel)
                hairline
                summaryRow("Scale", value: gravityLabel)
            }
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                    .fill(LivelyBrand.surfaceContainerLow)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                    .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous))

            HStack(alignment: .top, spacing: LivelyBrand.Spacing.sm) {
                PhIcon("check-circle", size: 18, filled: true)
                    .foregroundStyle(LivelyBrand.primary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: LivelyBrand.Spacing.tiny) {
                    Text("Copied to Lively Library")
                        .font(LivelyBrand.Typography.labelMd)
                        .foregroundStyle(LivelyBrand.onSurface)
                    Text("Lively copies this video into its app library, so moving or deleting the original file on disk will not break your wallpaper.")
                        .font(LivelyBrand.Typography.bodySm)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(LivelyBrand.Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                    .fill(LivelyBrand.surfaceContainerLow)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                    .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
            )
        }
    }

    private func summaryRow(_ title: String, value: String) -> some View {
        HStack(spacing: LivelyBrand.Spacing.md) {
            Text(title)
                .font(LivelyBrand.Typography.labelMd)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
            Spacer(minLength: LivelyBrand.Spacing.sm)
            Text(value)
                .font(LivelyBrand.Typography.labelMd)
                .foregroundStyle(LivelyBrand.onSurface)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.horizontal, LivelyBrand.Spacing.md)
        .padding(.vertical, LivelyBrand.Spacing.sm)
        .frame(minHeight: LivelyBrand.Spacing.controlMin)
    }

    private var hairline: some View {
        Rectangle()
            .fill(LivelyBrand.outlineVariant)
            .frame(height: 1)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: LivelyBrand.Spacing.sm) {
            PhIcon(systemName: "exclamationmark.triangle.fill", size: 16)
                .foregroundStyle(LivelyBrand.error)
                .accessibilityHidden(true)
            Text(message)
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onErrorContainer)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(LivelyBrand.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .fill(LivelyBrand.errorContainer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .strokeBorder(LivelyBrand.error.opacity(0.45), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(message)
    }

    // MARK: - Chrome

    private var stepTabs: some View {
        HStack(spacing: LivelyBrand.Spacing.lg) {
            ForEach(Step.allCases, id: \.self) { item in
                let isCurrent = item == step
                let enabled = canOpen(item)
                Button {
                    open(item)
                } label: {
                    Text(item.title)
                        .font(LivelyBrand.Typography.labelMd)
                        .foregroundStyle(isCurrent ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
                        .padding(.bottom, LivelyBrand.Spacing.sm)
                }
                .buttonStyle(PressScaleButtonStyle())
                .focusEffectDisabled()
                .disabled(!enabled)
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
                .accessibilityHint(enabled ? "" : "Choose a video first")
            }
            Spacer(minLength: 0)
        }
        .background(alignment: .bottom) {
            hairline
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Import steps")
    }

    private var footer: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            Spacer(minLength: 0)
            if step != .choose {
                LivelySecondaryButton(title: "Back", action: dismiss)
                    .disabled(isImporting)
                    .opacity(isImporting ? 0.45 : 1)
            }
            LivelySecondaryButton(title: "Cancel", action: dismiss)
                .disabled(isImporting)
                .opacity(isImporting ? 0.45 : 1)
                .keyboardShortcut(.cancelAction)
            primaryControl
        }
        .padding(LivelyBrand.Spacing.lg)
        .overlay(alignment: .top) { hairline }
    }

    @ViewBuilder
    private var primaryControl: some View {
        if step == .confirm {
            LivelyPrimaryButton(title: isImporting ? "Adding\u{2026}" : "Add & Apply", action: importAndApply)
                .disabled(!canImport)
                .opacity(canImport ? 1 : 0.45)
                .keyboardShortcut(.defaultAction)
        } else {
            LivelyPrimaryButton(title: "Continue", action: goForward)
                .disabled(!canContinue)
                .opacity(canContinue ? 1 : 0.45)
                .keyboardShortcut(.defaultAction)
        }
    }

    // MARK: - Labels

    private var chosenName: String {
        if let name = summary?.fileName, !name.isEmpty { return name }
        return sourceURL?.lastPathComponent ?? "Video"
    }

    private var modeLabel: String {
        mode == .appearance ? "Light & Dark" : "Wallpaper"
    }

    private var gravityLabel: String {
        gravity.title
    }

    private var assignLabel: String {
        switch assignTarget {
        case .libraryOnly:
            return "Library Only"
        case .space(let key):
            if let index = screenList.firstIndex(where: { $0.spaceKey == key }) {
                return displayLabel(screenList[index], index: index)
            }
            return "This Display"
        }
    }

    private var assignOptions: [Choice<AssignTarget>] {
        var options = screenList.enumerated().map { index, space in
            Choice(value: AssignTarget.space(space.spaceKey), label: displayLabel(space, index: index))
        }
        options.append(Choice(value: .libraryOnly, label: "Library Only"))
        return options
    }

    private var targetBinding: Binding<AssignTarget> {
        Binding(
            get: { assignTarget },
            set: { newValue in
                didPickTarget = true
                assignTarget = newValue
            }
        )
    }

    private var canContinue: Bool {
        sourceURL != nil && !isValidating && !isImporting
    }

    private var canImport: Bool {
        sourceURL != nil && !isValidating && !isImporting
    }

    // MARK: - Navigation

    private func canOpen(_ step: Step) -> Bool {
        switch step {
        case .choose:
            return !isImporting
        case .preview, .confirm:
            return sourceURL != nil && !isValidating && !isImporting
        }
    }

    private func open(_ next: Step) {
        guard canOpen(next), next != step else { return }
        withAnimation(reduceMotion ? nil : LivelyBrand.Motion.normal) {
            step = next
        }
    }

    private func goForward() {
        guard let next = step.next else { return }
        open(next)
    }

    /// Back, Cancel, and Escape leave the sheet. Ignored while a copy is in progress.
    private func dismiss() {
        guard !isImporting else { return }
        onClose()
    }

    // MARK: - Choose

    private func chooseVideo() {
        guard !isValidating, !isImporting else { return }
        NSApp.activate()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ["mp4", "mov", "m4v"].compactMap { UTType(filenameExtension: $0) }
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.message = "Choose a video wallpaper"
        panel.prompt = "Choose"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                await accept(url)
            }
        }
    }

    private func acceptDrop(_ providers: [NSItemProvider]) -> Bool {
        guard !isImporting, let provider = providers.first else { return false }
        provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, _ in
            guard
                let data = item as? Data,
                let url = URL(dataRepresentation: data, relativeTo: nil)
            else {
                Task { @MainActor in
                    self.report("Couldn\u{2019}t read that video.")
                }
                return
            }
            Task { @MainActor in
                await self.accept(url)
            }
        }
        return true
    }

    @MainActor
    private func accept(_ url: URL) async {
        guard !isImporting else { return }
        validateGeneration += 1
        let generation = validateGeneration
        isValidating = true
        errorMessage = nil
        let outcome = await VideoValidator.validate(url)
        guard generation == validateGeneration else { return }
        isValidating = false
        switch outcome {
        case .invalid(let message):
            report(message)
        case .valid:
            sourceURL = url
            errorMessage = nil
            summary = await VideoFileSummary.make(from: url)
            guard generation == validateGeneration else { return }
        }
    }

    // MARK: - Import

    private func importAndApply() {
        guard canImport, let url = sourceURL else { return }
        isImporting = true
        errorMessage = nil
        let mode = self.mode
        let gravity = self.gravity
        let target = assignTarget
        Task { @MainActor in
            await self.performImport(url, mode: mode, gravity: gravity, target: target)
        }
    }

    @MainActor
    private func performImport(
        _ url: URL,
        mode: DynamicMode,
        gravity: VideoGravity,
        target: AssignTarget
    ) async {
        defer { isImporting = false }
        switch await VideoValidator.validate(url) {
        case .invalid(let message):
            report(message)
            return
        case .valid:
            break
        }

        let item: LibraryWallpaper
        do {
            item = try WallpaperLibraryManager.shared.add(from: url)
        } catch let error as WallpaperLibraryManager.LibraryError {
            report(error.errorDescription ?? "Couldn\u{2019}t copy this video into the Lively Library.")
            return
        } catch {
            report("Couldn\u{2019}t copy this video into the Lively Library.")
            return
        }

        guard let libraryURL = WallpaperLibraryManager.shared.resolvedURL(for: item) else {
            report("Couldn\u{2019}t copy this video into the Lively Library.")
            return
        }

        if case .space(let key) = target {
            var wallpaper = configStore.configs[key]?.dynamicWallpaper ?? DynamicWallpaper()
            wallpaper.mode = mode
            wallpaper.videoGravity = gravity
            switch mode {
            case .staticVideo:
                wallpaper.staticURL = libraryURL
            case .appearance:
                wallpaper.lightURL = libraryURL
                wallpaper.darkURL = libraryURL
            }
            configStore.assign(dynamicWallpaper: wallpaper, toSpaceKey: key)
        }
        onClose()
    }

    private func report(_ message: String) {
        errorMessage = message
        AccessibilityNotification.Announcement(message).post()
    }

    // MARK: - Displays

    private func refreshScreens() {
        let spaces = spaceMonitor.screenSpaces
        screenList = spaces
        switch assignTarget {
        case .space(let key) where !spaces.contains(where: { $0.spaceKey == key }):
            assignTarget = defaultTarget(in: spaces)
        case .libraryOnly where !didPickTarget:
            assignTarget = defaultTarget(in: spaces)
        default:
            if !didPickTarget {
                assignTarget = defaultTarget(in: spaces)
            }
        }
    }

    private func defaultTarget(in spaces: [ScreenSpace]) -> AssignTarget {
        if let key = WallpaperLibraryManager.shared.spaceKeyTarget,
           spaces.contains(where: { $0.spaceKey == key }) {
            return .space(key)
        }
        if let first = spaces.first {
            return .space(first.spaceKey)
        }
        return .libraryOnly
    }

    private func displayLabel(_ space: ScreenSpace, index: Int) -> String {
        let name = space.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = name.isEmpty ? "Display \(index + 1)" : name
        let duplicates = screenList.filter { $0.displayName == space.displayName }.count
        if !name.isEmpty, duplicates > 1 {
            return "\(base) \(index + 1)"
        }
        return base
    }
}

// MARK: - Flow types

private enum Step: Int, CaseIterable {
    case choose, preview, confirm

    var title: String {
        switch self {
        case .choose: return "1. Choose Video"
        case .preview: return "2. Preview & Mode"
        case .confirm: return "3. Confirm"
        }
    }

    var next: Step? { Step(rawValue: rawValue + 1) }
}

private enum AssignTarget: Hashable {
    case space(String)
    case libraryOnly
}

private struct Choice<Value: Hashable>: Identifiable {
    var value: Value
    var label: String
    var id: Value { value }
}

private struct AddFlowSegments<Value: Hashable>: View {
    @Binding var selection: Value
    var options: [Choice<Value>]
    var accessibilityLabel: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: LivelyBrand.Spacing.tiny) {
            ForEach(options) { option in
                let isOn = selection == option.value
                Button {
                    withAnimation(reduceMotion ? nil : LivelyBrand.Motion.fast) {
                        selection = option.value
                    }
                } label: {
                    Text(option.label)
                        .font(LivelyBrand.Typography.labelSm)
                        .foregroundStyle(isOn ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, LivelyBrand.Spacing.md)
                        .frame(minHeight: LivelyBrand.Spacing.controlMin)
                        .background {
                            if isOn {
                                RoundedRectangle(cornerRadius: LivelyBrand.Radius.xs, style: .continuous)
                                    .fill(colorScheme == .dark
                                          ? LivelyBrand.surfaceContainerHighest
                                          : LivelyBrand.surfaceContainerLowest)
                            }
                        }
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel(option.label)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(LivelyBrand.Spacing.tiny)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm, style: .continuous)
                .fill(LivelyBrand.surfaceContainer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm, style: .continuous)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityLabel)
    }
}

private struct VideoFileSummary: Equatable {
    var fileName: String
    var resolution: String?
    var fps: String?
    var codec: String?
    var fileSize: String?

    /// Choose row: resolution, frame rate, and size. Codec stays on the preview and confirm lines.
    var chooseLine: String { joined(resolution, fps, fileSize) }
    /// Preview overlay: resolution, frame rate, and codec.
    var previewLine: String { joined(resolution, fps, codec) }
    /// Confirm header: resolution, frame rate, codec, and size.
    var confirmLine: String { joined(resolution, fps, codec, fileSize) }

    private func joined(_ parts: String?...) -> String {
        parts.compactMap { part in
            guard let part, !part.isEmpty else { return nil }
            return part
        }.joined(separator: " \u{00B7} ")
    }

    static func make(from url: URL) async -> VideoFileSummary {
        let fileName = url.lastPathComponent
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }

        var resolution: String?
        var fps: String?
        var codec: String?
        var fileSize: String?
        let asset = AVURLAsset(url: url)
        if let track = try? await asset.loadTracks(withMediaType: .video).first {
            let size = try? await track.load(.naturalSize)
            let transform = try? await track.load(.preferredTransform)
            let rate = try? await track.load(.nominalFrameRate)
            let descriptions = try? await track.load(.formatDescriptions)
            if let size, let transform {
                let rect = CGRect(origin: .zero, size: size).applying(transform)
                let width = Int(abs(rect.width).rounded())
                let height = Int(abs(rect.height).rounded())
                if width > 0, height > 0 {
                    resolution = "\(width) \u{00D7} \(height)"
                }
            }
            if let rate, rate > 1 {
                fps = "\(Int(rate.rounded()))fps"
            }
            if let subtype = descriptions?.first.map({ CMFormatDescriptionGetMediaSubType($0) }) {
                codec = codecLabel(subtype)
            }
        }
        if let bytes = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
            fileSize = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
        }
        return VideoFileSummary(
            fileName: fileName,
            resolution: resolution,
            fps: fps,
            codec: codec,
            fileSize: fileSize
        )
    }

    private static func codecLabel(_ code: FourCharCode) -> String {
        switch code {
        case kCMVideoCodecType_H264: return "H.264"
        case kCMVideoCodecType_HEVC: return "HEVC"
        default: return "Video"
        }
    }
}
