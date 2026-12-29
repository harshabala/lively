import SwiftUI

/// Shared pill-style tab bar used for primary and secondary navigation.
struct PillTabBar<Selection: Hashable>: View {
    let tabs: [(label: String, value: Selection)]
    @Binding var selection: Selection
    @Namespace private var tabIndicator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(tabs.enumerated()), id: \.offset) { index, tab in
                tabButton(tab.label, value: tab.value, index: index, total: tabs.count)
            }
        }
        .padding(LivelyBrand.Spacing.tiny)
        .background(
            Capsule(style: .continuous)
                .fill(LivelyBrand.surfaceContainerLow)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    private func tabButton(_ label: String, value: Selection, index: Int, total: Int) -> some View {
        let isSelected = selection == value
        return Button {
            // Critically damped (bounce 0): high-frequency tab chrome must not overshoot.
            withAnimation(reduceMotion ? nil : LivelyBrand.Motion.normal) { selection = value }
        } label: {
            Text(label)
                .font(LivelyBrand.Typography.caption.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? LivelyBrand.foreground : LivelyBrand.mutedForeground)
                .padding(.horizontal, LivelyBrand.Spacing.md)
                .padding(.vertical, LivelyBrand.Spacing.sm)
                .frame(minHeight: 32)
                .background {
                    if isSelected {
                        Capsule(style: .continuous)
                            .fill(LivelyBrand.surfaceContainerLowest)
                            .matchedGeometryEffect(id: "pill", in: tabIndicator)
                    }
                }
        }
        .buttonStyle(PressScaleButtonStyle())
        .focusEffectDisabled()
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint("Tab \(index + 1) of \(total)")
    }
}

/// Lightweight pressed-state feedback for plain toolbar controls.
/// Apple-style: respond on press-down (scale + opacity), critically damped spring.
struct PressScaleButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(reduceMotion ? nil : LivelyBrand.Motion.press, value: configuration.isPressed)
    }
}