import SwiftUI

/// 32×32 icon button. Neutral tonal fill, no accent until hover.
struct LivelyIconButton: View {
    let systemImage: String
    let help: String
    var isActive: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PhIcon(systemName: systemImage, size: 16)
                .foregroundStyle(isActive ? LivelyBrand.onSurface : LivelyBrand.onSurfaceVariant)
                .frame(width: LivelyBrand.Spacing.controlMin, height: LivelyBrand.Spacing.controlMin)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .fill(isActive ? LivelyBrand.surfaceContainerHigh : LivelyBrand.surfaceContainerLow)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
        }
        .buttonStyle(PressScaleButtonStyle())
        .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
        .help(help)
        .accessibilityLabel(help)
    }
}

struct LivelyPrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: LivelyBrand.Spacing.xs) {
                if let systemImage {
                    PhIcon(systemName: systemImage, size: 16)
                }
                Text(title)
                    .font(LivelyBrand.Typography.label)
            }
            .foregroundStyle(LivelyBrand.onPrimary)
            .padding(.horizontal, LivelyBrand.Spacing.md)
            .frame(height: LivelyBrand.Spacing.controlMin)
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                    .fill(LivelyBrand.primary)
            )
            .contentShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
        }
        .buttonStyle(PressScaleButtonStyle())
        .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
    }
}

struct LivelySecondaryButton: View {
    let title: String
    var systemImage: String? = nil
    var role: Role = .normal
    let action: () -> Void

    enum Role {
        case normal
        case destructive
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: LivelyBrand.Spacing.xs) {
                if let systemImage {
                    PhIcon(systemName: systemImage, size: 16)
                }
                Text(title)
                    .font(LivelyBrand.Typography.label)
            }
            .foregroundStyle(role == .destructive ? LivelyBrand.error : LivelyBrand.onSurface)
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
            .contentShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
        }
        .buttonStyle(PressScaleButtonStyle())
        .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
    }
}

/// Floating menu surface. Callers supply rows.
struct LivelyMenuSurface<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
            content()
        }
        .padding(LivelyBrand.Spacing.xs)
        .frame(minWidth: 210, alignment: .leading)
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

struct LivelyMenuRow: View {
    let title: String
    var systemImage: String? = nil
    var isDestructive: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: LivelyBrand.Spacing.sm) {
                if let systemImage {
                    PhIcon(systemName: systemImage, size: 16)
                        .frame(width: 16)
                }
                Text(title)
                    .font(isDestructive ? LivelyBrand.Typography.labelMd : LivelyBrand.Typography.bodySm)
                Spacer(minLength: 0)
            }
            .foregroundStyle(isDestructive ? LivelyBrand.error : LivelyBrand.onSurface)
            .padding(.horizontal, LivelyBrand.Spacing.md)
            .padding(.vertical, LivelyBrand.Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: LivelyBrand.Spacing.controlMin, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm))
        }
        .buttonStyle(LivelyMenuRowStyle(isDestructive: isDestructive))
    }
}

private struct LivelyMenuRowStyle: ButtonStyle {
    var isDestructive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                    .fill(configuration.isPressed
                          ? (isDestructive ? LivelyBrand.errorContainer : LivelyBrand.surfaceContainerHigh)
                          : Color.clear)
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : LivelyBrand.Motion.press, value: configuration.isPressed)
    }
}
