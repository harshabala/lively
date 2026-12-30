import SwiftUI
import AppKit
import CoreText

public enum LivelyFonts {
    public static func register() {
        _registerOnce
    }
    private static let _registerOnce: Void = {
        // `urls(forResourcesWithExtension:subdirectory:)` returns an empty array,
        // not nil, when the subdirectory is absent. `??` would stop there and
        // never see the fonts SPM flattens into the bundle root.
        let exts = ["ttf", "otf"]
        var seen = Set<URL>()
        for ext in exts {
            for subdirectory in ["Fonts", nil] as [String?] {
                let found = Bundle.module.urls(forResourcesWithExtension: ext, subdirectory: subdirectory) ?? []
                for url in found where seen.insert(url).inserted {
                    CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
                }
            }
        }
    }()
}

public enum Ph {
    static let regular: [String: UInt32] = [
        "arrow-circle-down": 0xe028,
        "arrows-in-simple": 0xe09e,
        "arrows-out-simple": 0xe0a6,
        "battery-charging": 0xe0ba,
        "battery-low": 0xe0c4,
        "caret-down": 0xe136,
        "caret-up": 0xe13c,
        "check": 0xe182,
        "check-circle": 0xe184,
        "clock": 0xe19a,
        "copy": 0xe1ca,
        "desktop": 0xe560,
        "dots-three": 0xe1fe,
        "download-simple": 0xe20c,
        "file-video": 0xea22,
        "film-reel": 0xe8c0,
        "film-strip": 0xe792,
        "folder": 0xe24a,
        "folder-open": 0xe256,
        "gear": 0xe270,
        "images": 0xe836,
        "lightbulb": 0xe2dc,
        "pause": 0xe39e,
        "pill": 0xe700,
        "play": 0xe3d0,
        "plus": 0xe3d4,
        "power": 0xe3da,
        "shuffle": 0xe422,
        "speaker-high": 0xe44a,
        "speaker-slash": 0xe45a,
        "sun": 0xe472,
        "trash": 0xe4a6,
        "video": 0xe740,
        "video-camera": 0xe4da,
        "warning": 0xe4e0,
        "x": 0xe4f6,
    ]
    static let fill: [String: UInt32] = [
        "arrow-circle-down": 0xe028,
        "arrows-in-simple": 0xe09e,
        "arrows-out-simple": 0xe0a6,
        "battery-charging": 0xe0ba,
        "battery-low": 0xe0c4,
        "caret-down": 0xe136,
        "caret-up": 0xe13c,
        "check": 0xe182,
        "check-circle": 0xe184,
        "clock": 0xe19a,
        "copy": 0xe1ca,
        "desktop": 0xe560,
        "dots-three": 0xe1fe,
        "download-simple": 0xe20c,
        "file-video": 0xea22,
        "film-reel": 0xe8c0,
        "film-strip": 0xe792,
        "folder": 0xe24a,
        "folder-open": 0xe256,
        "gear": 0xe270,
        "images": 0xe836,
        "lightbulb": 0xe2dc,
        "pause": 0xe39e,
        "pill": 0xe700,
        "play": 0xe3d0,
        "plus": 0xe3d4,
        "power": 0xe3da,
        "shuffle": 0xe422,
        "speaker-high": 0xe44a,
        "speaker-slash": 0xe45a,
        "sun": 0xe472,
        "trash": 0xe4a6,
        "video": 0xe740,
        "video-camera": 0xe4da,
        "warning": 0xe4e0,
        "x": 0xe4f6,
    ]

    /// SF Symbol names used in the app, mapped to the Phosphor icon in the Stitch screens.
    static let symbols: [String: String] = [
        "pause": "pause",
        "play": "play",
        "play.fill": "play",
        "plus": "plus",
        "ellipsis": "dots-three",
        "arrow.down.right.and.arrow.up.left": "arrows-in-simple",
        "arrow.up.left.and.arrow.down.right": "arrows-out-simple",
        "display": "desktop",
        "photo.on.rectangle": "images",
        "gearshape": "gear",
        "gear": "gear",
        "shuffle": "shuffle",
        "clock": "clock",
        "chevron.down": "caret-down",
        "chevron.up": "caret-up",
        "folder": "folder-open",
        "trash": "trash",
        "speaker.slash": "speaker-slash",
        "speaker.wave.2": "speaker-high",
        "xmark": "x",
        "lightbulb": "lightbulb",
        "square.on.square": "copy",
        "rectangle.on.rectangle": "copy",
        "film": "film-strip",
        "checkmark": "check",
        "checkmark.circle": "check-circle",
        "checkmark.circle.fill": "check-circle",
        "exclamationmark.triangle": "warning",
        "exclamationmark.triangle.fill": "warning",
        "doc.on.doc": "copy",
        "arrow.down.to.line": "download-simple",
        "video": "video-camera",
        "sun.max": "sun",
        "arrow.down.circle": "arrow-circle-down",
    ]

    public static func character(for symbolOrName: String, filled: Bool = false) -> String? {
        let name = symbols[symbolOrName] ?? symbolOrName
        let table = filled ? fill : regular
        guard let scalar = table[name] ?? regular[name], let uni = UnicodeScalar(scalar) else { return nil }
        return String(uni)
    }
}

struct PhIcon: View {
    var name: String
    var size: CGFloat = 16
    var filled: Bool = false

    init(_ name: String, size: CGFloat = 16, filled: Bool = false) {
        self.name = name
        self.size = size
        self.filled = filled
    }

    init(systemName: String, size: CGFloat = 16) {
        self.name = systemName
        self.size = size
        self.filled = systemName.hasSuffix(".fill")
    }

    var body: some View {
        let _ = LivelyFonts.register()
        let face = filled ? "Phosphor-Fill" : "Phosphor"
        if let glyph = Ph.character(for: name, filled: filled), let nsFont = NSFont(name: face, size: size) {
            Text(glyph)
                .font(Font(nsFont))
                .accessibilityHidden(true)
        } else {
            Image(systemName: name)
                .font(.system(size: size))
                .accessibilityHidden(true)
        }
    }
}
