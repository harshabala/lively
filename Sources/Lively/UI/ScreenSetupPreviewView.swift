import SwiftUI
import AppKit

/// Scaled live map of connected displays with wallpaper thumbnail previews.
struct ScreenSetupPreviewView: View {
    @ObservedObject var spaceMonitor: SpaceMonitor
    @ObservedObject var configStore: ConfigStore
    var onManageDisplay: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                    Text("Screen Setup")
                        .font(LivelyBrand.Typography.label)
                        .foregroundStyle(LivelyBrand.onSurface)
                    Text("Connected macOS displays and active wallpaper assignments.")
                        .font(LivelyBrand.Typography.bodySm)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                }
                Spacer(minLength: LivelyBrand.Spacing.sm)
                LivelySecondaryButton(title: "Detect Displays") { spaceMonitor.refresh() }
            }
            if spaceMonitor.screenSpaces.isEmpty {
                emptyState
            } else {
                displayMap
                    .frame(maxWidth: .infinity)
                    .frame(height: 140)
                    .padding(LivelyBrand.Spacing.md)
                    .background(
                        RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                            .fill(LivelyBrand.surfaceContainerLow)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                            .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                    )
                    .onTapGesture(perform: onManageDisplay)
                    .accessibilityHint("Opens Displays to assign wallpapers")
            }
        }
        .padding(LivelyBrand.Spacing.lg)
        .background(LivelyBrand.surfaceContainerLowest, in: RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    private var emptyState: some View {
        VStack(spacing: LivelyBrand.Spacing.sm) {
            PhIcon(systemName: "display.2", size: 16)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
            Text("No displays detected")
                .font(LivelyBrand.Typography.title)
                .foregroundStyle(LivelyBrand.onSurface)
            Text("Connect a monitor or enable Screen Recording for Lively.")
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(LivelyBrand.Spacing.xl)
        .background(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .fill(LivelyBrand.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    private var displayMap: some View {
        GeometryReader { geo in
            let layout = DisplayLayoutCalculator.layout(
                spaces: spaceMonitor.screenSpaces,
                in: geo.size,
                padding: 12
            )
            ZStack(alignment: .topLeading) {
                ForEach(layout) { item in
                    DisplayPreviewCard(
                        space: item.space,
                        configStore: configStore,
                        frame: item.frame
                    )
                    .frame(width: item.frame.width, height: item.frame.height)
                    .position(
                        x: item.frame.midX,
                        y: item.frame.midY
                    )
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

// MARK: - Layout math

struct DisplayLayoutItem: Identifiable {
    var id: String { space.id }
    let space: ScreenSpace
    let frame: CGRect
}

@MainActor
enum DisplayLayoutCalculator {
    static func layout(spaces: [ScreenSpace], in size: CGSize, padding: CGFloat) -> [DisplayLayoutItem] {
        guard !spaces.isEmpty else { return [] }

        let frames = spaces.map { $0.screen.frame }
        let union = frames.reduce(CGRect.null) { $0.union($1) }
        guard union.width > 0, union.height > 0 else { return [] }

        let available = CGSize(
            width: max(size.width - padding * 2, 1),
            height: max(size.height - padding * 2, 1)
        )
        let scale = min(available.width / union.width, available.height / union.height)

        let scaledUnion = CGSize(width: union.width * scale, height: union.height * scale)
        let originX = padding + (available.width - scaledUnion.width) / 2
        // Flip Y: AppKit bottom-left origin → SwiftUI top-left
        let originY = padding + (available.height - scaledUnion.height) / 2

        return spaces.map { space in
            let f = space.screen.frame
            let x = originX + (f.minX - union.minX) * scale
            let y = originY + (union.maxY - f.maxY) * scale
            let w = max(f.width * scale, 48)
            let h = max(f.height * scale, 32)
            return DisplayLayoutItem(space: space, frame: CGRect(x: x, y: y, width: w, height: h))
        }
    }
}

// MARK: - Per-display card

private struct DisplayPreviewCard: View {
    let space: ScreenSpace
    let configStore: ConfigStore
    let frame: CGRect

    private var wallpaperURL: URL? {
        let appearance = NSApp?.effectiveAppearance
        return configStore.resolvedURL(for: space.spaceKey, appearance: appearance)
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if let url = wallpaperURL {
                    VideoThumbnailView(
                        url: url,
                        height: frame.height,
                        cornerRadius: LivelyBrand.Radius.sm,
                        showLabels: frame.height > 64
                    )
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                            .fill(LivelyBrand.surfaceContainer)
                        VStack(spacing: LivelyBrand.Spacing.xs) {
                            PhIcon(systemName: "display", size: 16)
                                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                            if frame.height > 56 {
                                Text("No wallpaper")
                                    .font(LivelyBrand.Typography.labelSm)
                                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                            }
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))

            Text(space.displayName)
                .font(LivelyBrand.Typography.labelSm)
                .foregroundStyle(LivelyBrand.onSurface)
                .lineLimit(1)
                .padding(.horizontal, LivelyBrand.Spacing.xs)
                .frame(minHeight: 16)
                .background(LivelyBrand.surfaceContainerLowest.opacity(0.92), in: RoundedRectangle(cornerRadius: LivelyBrand.Radius.xs))
                .padding(LivelyBrand.Spacing.xs)
        }
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(space.displayName), \(wallpaperURL == nil ? "no wallpaper assigned" : "wallpaper assigned")")
    }
}

