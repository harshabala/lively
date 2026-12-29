import SwiftUI
import AppKit

/// Lively 2.0 — Minimal Mist. Hex values are the Stitch design system
/// (`design-systems/lively-v2`). SF Pro and SF Mono stand in for the web faces
/// Instrument Sans and Source Code Pro. SF Symbols stand in for Phosphor.
enum LivelyBrand {
    static let primary = adaptive(light: "#00685F", dark: "#1E7A70")
    static let onPrimary = adaptive(light: "#FFFFFF", dark: "#FFFFFF")
    static let primaryContainer = adaptive(light: "#00544D", dark: "#278E82")
    static let onPrimaryContainer = adaptive(light: "#F4FFFC", dark: "#FFFFFF")
    /// Kept for existing call sites. Not a fill for navigation.
    static let primarySoft = adaptive(light: "#6BD8CB", dark: "#278E82")

    static let secondary = adaptive(light: "#535C5B", dark: "#A6CFC8")
    static let onSecondary = adaptive(light: "#FFFFFF", dark: "#0E3632")
    static let secondaryContainer = adaptive(light: "#E4E9E8", dark: "#274D48")
    static let onSecondaryContainer = adaptive(light: "#181B1B", dark: "#95BDB6")

    static let tertiary = adaptive(light: "#924628", dark: "#FFB59A")
    static let onTertiary = adaptive(light: "#FFFFFF", dark: "#591C02")
    static let tertiaryContainer = adaptive(light: "#B05E3D", dark: "#D27956")
    static let onTertiaryContainer = adaptive(light: "#FFFBFF", dark: "#390E00")

    static let error = adaptive(light: "#BA1A1A", dark: "#FFB4AB")
    static let onError = adaptive(light: "#FFFFFF", dark: "#690005")
    static let errorContainer = adaptive(light: "#FFDAD6", dark: "#93000A")
    static let onErrorContainer = adaptive(light: "#93000A", dark: "#FFDAD6")

    static let background = adaptive(light: "#F7F8F8", dark: "#0F1413")
    static let onBackground = adaptive(light: "#181B1B", dark: "#DEE4E1")
    static let surface = background
    static let surfaceDim = adaptive(light: "#D8DCDC", dark: "#0F1413")
    static let surfaceBright = adaptive(light: "#FFFFFF", dark: "#353A39")
    static let surfaceContainerLowest = adaptive(light: "#FFFFFF", dark: "#0A0F0E")
    static let surfaceContainerLow = adaptive(light: "#F1F3F3", dark: "#171D1C")
    static let surfaceContainer = adaptive(light: "#EAECEC", dark: "#1B2120")
    static let surfaceContainerHigh = adaptive(light: "#E3E6E6", dark: "#262B2A")
    static let surfaceContainerHighest = adaptive(light: "#DCE0E0", dark: "#303635")
    static let onSurface = onBackground
    static let surfaceVariant = adaptive(light: "#E4E9E8", dark: "#3D4947")
    static let onSurfaceVariant = adaptive(light: "#535C5B", dark: "#BCC9C6")
    static let outline = adaptive(light: "#727A79", dark: "#879391")
    static let outlineVariant = adaptive(light: "#D0D5D5", dark: "#3D4947")
    static let inverseSurface = adaptive(light: "#2C3130", dark: "#DEE4E1")
    static let inverseOnSurface = adaptive(light: "#F1F3F3", dark: "#2C3130")
    static let inversePrimary = adaptive(light: "#6BD8CB", dark: "#006A61")

    static let destructive = error
    static let onDestructive = onError
    static let clearButtonBackground = errorContainer
    static let overlayBackground = Color.black.opacity(0.28)

    static var foreground: Color { onSurface }
    static var mutedForeground: Color { onSurfaceVariant }
    static var border: Color { outlineVariant }
    static var card: Color { surfaceContainerLowest }
    static var controlFill: Color { surfaceContainerLow }
    /// Selection is a tonal step plus a hairline, not a teal wash.
    static var selectionFill: Color { surfaceContainerHigh }

    enum Spacing {
        static let tiny: CGFloat = 2
        static let xs: CGFloat = 4
        static let xxs: CGFloat = 6
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        static let xxxl: CGFloat = 48
        static let controlMin: CGFloat = 32
    }

    enum Radius {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 6
        static let navItem: CGFloat = 8
        static let md: CGFloat = 8
        static let lg: CGFloat = 12
        static let xl: CGFloat = 16
        static let full: CGFloat = 9999
    }

    /// Instrument Sans and Source Code Pro, the faces in the Stitch design.
    /// Weights: 700 display, 600 headings, 500 controls, 400 body.
    enum Typography {
        static let display = sans(36, .bold)
        static let headline = sans(24, .semibold)
        static let headlineMd = sans(18, .semibold)
        static let title = sans(15, .semibold)
        static let nav = sans(13, .medium)
        static let section = sans(15, .semibold)
        static let body = sans(14, .regular)
        static let bodySm = sans(12, .regular)
        static let caption = sans(13, .medium)
        static let footnote = sans(12, .regular)
        static let label = sans(13, .medium)
        static let labelMd = sans(12, .medium)
        static let labelSm = sans(12, .medium)
        static let mono = monoFace(12)
        static let badge = sans(12, .medium)
        static let iconSmall = sans(16, .regular)
        static let iconControl = sans(18, .regular)
        static let iconLarge = sans(28, .light)

        private static func sans(_ size: CGFloat, _ weight: Font.Weight) -> Font {
            LivelyFonts.register()
            return Font.custom("Instrument Sans", size: size).weight(weight)
        }

        private static func monoFace(_ size: CGFloat) -> Font {
            LivelyFonts.register()
            return Font.custom("Source Code Pro Medium", size: size)
        }
    }

    enum Shadow {
        static let color = Color(red: 0.09, green: 0.11, blue: 0.11).opacity(0.12)
        static let radius: CGFloat = 16
        static let x: CGFloat = 0
        static let y: CGFloat = 8
    }

    enum Motion {
        public static var isReduceMotionEnabled: Bool {
            NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        }

        public static func resolved(_ animation: Animation, reduceMotion: Bool? = nil) -> Animation? {
            let shouldReduce = reduceMotion ?? isReduceMotionEnabled
            return shouldReduce ? nil : animation
        }

        static let press = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.18)
        static let fast = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.18)
        static let normal = Animation.timingCurve(0.2, 0, 0, 1, duration: 0.22)
        static let exit = Animation.timingCurve(0.3, 0, 1, 1, duration: 0.15)
        static let dropTarget = fast
    }

    static var contentTransition: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 6)),
            removal: .opacity.combined(with: .offset(y: 2))
        )
    }

    static let popoverWidth: CGFloat = 400
    static let workspaceWidth: CGFloat = 1060
    static let workspaceHeight: CGFloat = 720
    static let headerHeight: CGFloat = 52

    private static func adaptive(light: String, dark: String) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        })
    }
}

/// Borderless squircle mark. 28pt in headers, never boxed.
/// Dark mode uses the dark Mechazilla mark from the Stitch screens.
struct LivelyAppMark: View {
    var size: CGFloat = 28
    /// The menu-bar popover puts three twinkling dots on the mark. Window headers do not.
    var showsStars: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewState private var twinkle = false

    private var mark: NSImage? {
        colorScheme == .dark ? MarkImage.dark : MarkImage.light
    }

    var body: some View {
        ZStack {
            if let mark {
                Image(nsImage: mark)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            }
            if showsStars {
                star(x: 0.28, y: 0.18, delay: 0)
                star(x: 0.72, y: 0.18, delay: 0.5)
                star(x: 0.82, y: 0.32, delay: 1.2)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .onAppear { playStars() }
        .onChange(of: reduceMotion) { _, _ in playStars() }
    }

    private func star(x: CGFloat, y: CGFloat, delay: Double) -> some View {
        Circle()
            .fill(Color.white)
            .frame(width: 2, height: 2)
            .scaleEffect(reduceMotion ? 1 : (twinkle ? 1.2 : 0.8))
            .opacity(reduceMotion ? 0.7 : (twinkle ? 1 : 0.25))
            .position(x: size * x, y: size * y)
            .animation(
                reduceMotion ? nil : .easeInOut(duration: 2.8).repeatForever(autoreverses: true).delay(delay),
                value: twinkle
            )
            .allowsHitTesting(false)
    }

    private func playStars() {
        twinkle = showsStars && !reduceMotion
    }
}

private enum MarkImage {
    static let light = image(named: "lively_icon_light_mark")
    static let dark = image(named: "lively_icon_dark_mark")

    static func image(named name: String) -> NSImage? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }
}

private extension NSColor {
    convenience init(hex: String) {
        let trimmed = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var value: UInt64 = 0
        Scanner(string: trimmed).scanHexInt64(&value)

        let red = CGFloat((value >> 16) & 0xFF) / 255
        let green = CGFloat((value >> 8) & 0xFF) / 255
        let blue = CGFloat(value & 0xFF) / 255

        self.init(srgbRed: red, green: green, blue: blue, alpha: 1)
    }
}
