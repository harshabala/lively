import SwiftUI
import ServiceManagement

/// First-launch welcome. Step 1 of the onboarding wizard: Starship introduction,
/// then the existing choose-or-skip actions.
struct WelcomeSheet: View {
    var onChooseVideo: () -> Void
    var onDismiss: () -> Void
    var onApply: (URL) -> Void = { _ in }

    @ViewState var step = 1
    @ViewState private var picked: URL?
    @ViewState private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @ObservedObject private var preferences = AppPreferences.shared

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: LivelyBrand.Spacing.lg) {
                    switch step {
                    case 1:
                        StarshipPreview()
                        introduction
                        featureRow
                    case 2:
                        menuBarStep
                    default:
                        starterStep
                    }
                }
                .padding(LivelyBrand.Spacing.lg)
            }
            .scrollIndicators(.visible)
            footer
        }
        .frame(width: 600, height: 548)
        .background(LivelyBrand.surfaceContainerLowest)
        .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.xl, style: .continuous)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .shadow(
            color: LivelyBrand.Shadow.color,
            radius: LivelyBrand.Shadow.radius,
            x: LivelyBrand.Shadow.x,
            y: LivelyBrand.Shadow.y
        )
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onDismiss)
        .onExitCommand(perform: onDismiss)
    }

    private var header: some View {
        HStack(spacing: LivelyBrand.Spacing.md) {
            HStack(spacing: LivelyBrand.Spacing.sm) {
                LivelyAppMark(size: 28)
                Text("Lively")
                    .font(LivelyBrand.Typography.title)
                    .foregroundStyle(LivelyBrand.onSurface)
            }
            Spacer(minLength: LivelyBrand.Spacing.sm)
            stepIndicator
        }
        .padding(.horizontal, LivelyBrand.Spacing.lg)
        .frame(height: LivelyBrand.headerHeight)
        .background(LivelyBrand.surfaceContainerLowest)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(height: 1)
        }
    }

    private var stepIndicator: some View {
        HStack(spacing: LivelyBrand.Spacing.xs) {
            stepPill("1. Welcome", isCurrent: step == 1)
            stepPill("2. Menu Bar", isCurrent: step == 2)
            stepPill("3. Starter", isCurrent: step == 3)
        }
        .padding(LivelyBrand.Spacing.xs)
        .background(Capsule(style: .continuous).fill(LivelyBrand.surfaceContainer))
        .overlay(Capsule(style: .continuous).strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(step) of 3")
    }

    private func stepPill(_ title: String, isCurrent: Bool) -> some View {
        Text(title)
            .font(LivelyBrand.Typography.labelSm)
            .foregroundStyle(isCurrent ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, LivelyBrand.Spacing.md)
            .padding(.vertical, LivelyBrand.Spacing.xs)
            .background {
                if isCurrent {
                    Capsule(style: .continuous)
                        .fill(selectedChip)
                }
            }
    }

    private var introduction: some View {
        HStack(alignment: .top, spacing: LivelyBrand.Spacing.md) {
            markedIcon
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                Text("Living Wallpapers for macOS")
                    .font(LivelyBrand.Typography.headlineMd)
                    .foregroundStyle(LivelyBrand.onSurface)
                    .accessibilityAddTraits(.isHeader)
                Text("Turn any inspiring 4K video into a living desktop wallpaper across every display and Space. Lively stays quiet in your menu bar and pauses automatically on low battery.")
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var markedIcon: some View {
        LivelyAppMark(size: 44)
            .frame(width: 44, height: 44)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.md, style: .continuous)
                    .fill(LivelyBrand.surfaceContainerLow)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.md, style: .continuous)
                    .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
            )
            .overlay {
                TwinkleField(stars: WelcomeSheet.iconStars)
                    .allowsHitTesting(false)
            }
            .accessibilityHidden(true)
    }

    private var featureRow: some View {
        HStack(alignment: .top, spacing: LivelyBrand.Spacing.sm) {
            feature(
                icon: "video-camera",
                title: "Native Playback",
                detail: "MP4, MOV, and M4V with hardware decode."
            )
            feature(
                icon: "desktop",
                title: "Per-Space Control",
                detail: "Unique loops for each display and Space."
            )
            feature(
                icon: "battery-charging",
                title: "Thermal Aware",
                detail: "Pauses on low battery or in fullscreen."
            )
        }
    }

    private func feature(icon: String, title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
            PhIcon(icon, size: 18)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .accessibilityHidden(true)
            Text(title)
                .font(LivelyBrand.Typography.labelMd)
                .foregroundStyle(LivelyBrand.onSurface)
                .fixedSize(horizontal: false, vertical: true)
            Text(detail)
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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

    private var menuBarStep: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            stepHeading(
                "Quick Access from Your Menu Bar",
                "Lively lives in the top menu bar, out of your Dock. Click its icon anytime to preview your active wallpaper, swap loops, or expand the full workspace."
            )
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
                HStack(spacing: LivelyBrand.Spacing.md) {
                    Text("Finder").fontWeight(.semibold)
                    Text("File")
                    Text("Edit")
                    Spacer()
                    Label { Text("Lively") } icon: { PhIcon("film-strip", size: 14) }
                        .padding(.horizontal, LivelyBrand.Spacing.sm)
                        .background(LivelyBrand.surfaceContainerHigh, in: RoundedRectangle(cornerRadius: LivelyBrand.Radius.xs))
                    Text("9:41 AM")
                }
                .font(LivelyBrand.Typography.labelSm)
                Text("Click the film-strip icon to pause, switch displays, or open Settings.")
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
            }
            .padding(LivelyBrand.Spacing.md)
            .background(LivelyBrand.surfaceContainerLow, in: RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
            switchRow("Launch Lively at Login", "Start quietly in the menu bar whenever you sign in to macOS.", isOn: loginBinding)
            switchRow("Auto-Pause on Battery", "Save power automatically when unplugged and below \(Int(preferences.batteryPauseThreshold))%.", isOn: $preferences.pauseOnBattery)
        }
    }

    private var starterStep: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            stepHeading("Pick Your First Wallpaper", "Choose a starter loop, or pick your own MP4 or MOV file from Finder.")
            if starters.isEmpty {
                Text("No starter loops on this Mac yet. Choose a video to get going.")
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .frame(maxWidth: .infinity, minHeight: 160)
                    .overlay(
                        RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                            .strokeBorder(LivelyBrand.outlineVariant, style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
                    )
            } else {
                HStack(spacing: LivelyBrand.Spacing.md) {
                    ForEach(starters, id: \.self) { url in starterCard(url) }
                }
            }
        }
    }

    /// Up to two videos already on this Mac: the Library first, then the starter-video script's folder.
    private var starters: [URL] {
        let library = WallpaperLibraryManager.shared
        var urls = library.items.compactMap { library.resolvedURL(for: $0) }
        if urls.isEmpty {
            let folder = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Lively Starter Videos")
            urls = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
                .filter { ["mp4", "mov", "m4v"].contains($0.pathExtension.lowercased()) }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        }
        return Array(urls.prefix(2))
    }

    private func starterCard(_ url: URL) -> some View {
        let selected = (picked ?? starters.first) == url
        let name = WallpaperLibraryManager.shared.item(matching: url)?.name
            ?? url.deletingPathExtension().lastPathComponent
        return Button { picked = url } label: {
            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                VideoThumbnailView(url: url, height: 130, cornerRadius: LivelyBrand.Radius.md, showLabels: false)
                    .frame(maxWidth: .infinity)
                    .frame(height: 130)
                    .clipped()
                HStack {
                    Text(name).font(LivelyBrand.Typography.labelMd).lineLimit(1)
                    Spacer()
                    if selected { PhIcon(systemName: "checkmark.circle.fill", size: 16).foregroundStyle(LivelyBrand.primary) }
                }
            }
            .padding(LivelyBrand.Spacing.xs)
            .overlay(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                    .strokeBorder(selected ? LivelyBrand.onSurface : LivelyBrand.outlineVariant, lineWidth: selected ? 2 : 1)
            )
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func stepHeading(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
            Text(title)
                .font(LivelyBrand.Typography.headlineMd)
                .foregroundStyle(LivelyBrand.onSurface)
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func switchRow(_ title: String, _ detail: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: LivelyBrand.Spacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(LivelyBrand.Typography.label)
                Text(detail)
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
            }
            Spacer()
            Toggle(title, isOn: isOn)
                .toggleStyle(.switch)
                .tint(LivelyBrand.primary)
                .labelsHidden()
        }
        .padding(LivelyBrand.Spacing.md)
        .background(LivelyBrand.surfaceContainerLow, in: RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
    }

    private var loginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin },
            set: { on in
                do {
                    if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                } catch {
                    LivelyLogger.config.error("Launch at login failed: \(error.localizedDescription)")
                }
                launchAtLogin = SMAppService.mainApp.status == .enabled
            }
        )
    }

    private var footer: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            if step == 1 {
                LivelySecondaryButton(title: "Skip Setup", action: onDismiss)
                    .keyboardShortcut(.cancelAction)
            } else {
                LivelySecondaryButton(title: "Back") { step -= 1 }
            }
            Spacer(minLength: 0)
            switch step {
            case 1:
                LivelyPrimaryButton(title: "Continue") { step = 2 }
            case 2:
                LivelyPrimaryButton(title: "Choose Starter Wallpaper") { step = 3 }
            default:
                LivelySecondaryButton(title: "Choose Video\u{2026}", action: onChooseVideo)
                LivelyPrimaryButton(title: "Finish & Apply") {
                    if let url = picked ?? starters.first { onApply(url) } else { onChooseVideo() }
                }
            }
        }
        .padding(.horizontal, LivelyBrand.Spacing.lg)
        .padding(.top, LivelyBrand.Spacing.md)
        .padding(.bottom, LivelyBrand.Spacing.lg)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(LivelyBrand.outlineVariant)
                .frame(height: 1)
        }
    }

    @Environment(\.colorScheme) private var colorScheme

    private var selectedChip: Color {
        colorScheme == .dark ? LivelyBrand.surfaceContainerHighest : LivelyBrand.surfaceContainerLowest
    }

    fileprivate static let previewStars: [TwinkleStar] = [
        TwinkleStar(x: 0.14, y: 0.18, size: 4, delay: 0, duration: 2.8),
        TwinkleStar(x: 0.34, y: 0.28, size: 4, delay: 0.5, duration: 3.1),
        TwinkleStar(x: 0.72, y: 0.16, size: 4, delay: 1.2, duration: 2.4),
        TwinkleStar(x: 0.86, y: 0.34, size: 4, delay: 1.9, duration: 3.4)
    ]

    fileprivate static let iconStars: [TwinkleStar] = [
        TwinkleStar(x: 0.28, y: 0.22, size: 2, delay: 0.2, duration: 2.8),
        TwinkleStar(x: 0.72, y: 0.16, size: 2, delay: 0.8, duration: 3.1),
        TwinkleStar(x: 0.80, y: 0.42, size: 2, delay: 1.4, duration: 2.4)
    ]
}

// MARK: - Starship preview

private struct StarshipPreview: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewState private var panning = false

    static let artwork = Bundle.module.url(forResource: "starship_catch", withExtension: "jpg")
        .flatMap { NSImage(contentsOf: $0) }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.08, blue: 0.08),
                    Color(red: 0.09, green: 0.15, blue: 0.14),
                    Color(red: 0.04, green: 0.07, blue: 0.07)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .scaleEffect(reduceMotion ? 1 : (panning ? 1.03 : 1))

            if let art = StarshipPreview.artwork {
                Color.clear
                    .overlay { Image(nsImage: art).resizable().aspectRatio(contentMode: .fill) }
                    .scaleEffect(reduceMotion ? 1 : (panning ? 1.03 : 1))
                    .accessibilityLabel("Starship descending into the launch tower")
            }

            TwinkleField(stars: WelcomeSheet.previewStars)
                .allowsHitTesting(false)

            VStack {
                Spacer(minLength: 0)
                HStack(alignment: .bottom, spacing: LivelyBrand.Spacing.sm) {
                    liveBadge
                    Spacer(minLength: LivelyBrand.Spacing.sm)
                    Text("Starship_Catch_4K.mp4")
                        .font(LivelyBrand.Typography.mono)
                        .foregroundStyle(Color.white.opacity(0.9))
                        .lineLimit(1)
                        .padding(.horizontal, LivelyBrand.Spacing.sm)
                        .padding(.vertical, LivelyBrand.Spacing.xs)
                        .background(
                            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm, style: .continuous)
                                .fill(Color.black.opacity(0.6))
                        )
                }
            }
            .padding(LivelyBrand.Spacing.md)
        }
        .aspectRatio(2.3, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg, style: .continuous)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Starship Catch live wallpaper preview")
        .onAppear { updatePan() }
        .onChange(of: reduceMotion) { _, _ in updatePan() }
    }

    private var liveBadge: some View {
        HStack(spacing: LivelyBrand.Spacing.xs) {
            Circle()
                .fill(LivelyBrand.primary)
                .frame(width: 6, height: 6)
            Text("LIVE \u{00B7} 4K 60fps")
                .font(LivelyBrand.Typography.mono)
                .foregroundStyle(Color.white)
        }
        .padding(.horizontal, LivelyBrand.Spacing.sm)
        .padding(.vertical, LivelyBrand.Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm, style: .continuous)
                .fill(Color.black.opacity(0.6))
        )
    }

    private func updatePan() {
        guard !reduceMotion else {
            panning = false
            return
        }
        withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) {
            panning = true
        }
    }
}

private struct TwinkleStar: Identifiable {
    let id = UUID()
    var x: CGFloat
    var y: CGFloat
    var size: CGFloat
    var delay: Double
    var duration: Double
}

private struct TwinkleField: View {
    var stars: [TwinkleStar]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            if !reduceMotion {
                ForEach(stars) { star in
                    TwinkleDot(delay: star.delay, duration: star.duration)
                        .frame(width: star.size, height: star.size)
                        .position(x: star.x * proxy.size.width, y: star.y * proxy.size.height)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

private struct TwinkleDot: View {
    var delay: Double
    var duration: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewState private var lit = false

    var body: some View {
        Circle()
            .fill(Color.white)
            .opacity(reduceMotion ? 0.72 : (lit ? 1 : 0.25))
            .scaleEffect(reduceMotion ? 1 : (lit ? 1.2 : 0.8))
            .onAppear { play() }
            .onChange(of: reduceMotion) { _, _ in play() }
    }

    private func play() {
        guard !reduceMotion else {
            lit = false
            return
        }
        withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true).delay(delay)) {
            lit = true
        }
    }
}
