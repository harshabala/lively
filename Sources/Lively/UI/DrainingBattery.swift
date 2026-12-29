import SwiftUI

/// Battery that drains from full down to the real charge, then turns amber and blinks.
struct DrainingBattery: View {
    let percent: Double
    var width: CGFloat = 44

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewState private var level: CGFloat = 1
    @ViewState private var low = false
    @ViewState private var dim = false

    var body: some View {
        let height = width * 0.5
        HStack(spacing: width * 0.03) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height * 0.24)
                    .strokeBorder(low ? LivelyBrand.tertiary : LivelyBrand.onSurfaceVariant, lineWidth: max(1.2, width * 0.035))
                RoundedRectangle(cornerRadius: height * 0.14)
                    .fill(low ? LivelyBrand.tertiary : LivelyBrand.primary)
                    .frame(width: max(width * 0.08, (width - height * 0.36) * level))
                    .padding(height * 0.18)
                    .opacity(dim ? 0.3 : 1)
            }
            .frame(width: width, height: height)
            Capsule()
                .fill(low ? LivelyBrand.tertiary : LivelyBrand.onSurfaceVariant)
                .frame(width: width * 0.07, height: height * 0.36)
        }
        .accessibilityElement()
        .accessibilityLabel("Battery \(Int(percent.rounded())) percent")
        .task(id: percent) {
            let target = CGFloat(min(max(percent, 0), 100) / 100)
            if reduceMotion { level = target; low = true; return }
            level = 1; low = false; dim = false
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(.easeInOut(duration: 1.6)) { level = target }
            try? await Task.sleep(for: .milliseconds(1250))
            withAnimation(.easeIn(duration: 0.45)) { low = true }
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeInOut(duration: 0.75).repeatForever(autoreverses: true)) { dim = true }
        }
    }
}
