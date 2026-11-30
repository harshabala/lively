// Design render harness: fixtures (test target only; product code is untouched).
//
// Fixture displays, fixture videos, an isolated AppPreferences domain and the
// small runtime substitutions the harness needs to render real SwiftUI views with
// made-up data. Nothing here ships in the app; it runs only when
// LIVELY_RENDER_DIR is set (see RenderHarnessTests.swift and design/README.md).

import AppKit
import AVFoundation
import ObjectiveC
@testable import LivelyCore

// MARK: - Fixture displays

/// A fake `NSScreen` so `SpaceMonitor` sees fixture displays instead of the
/// real ones on the machine that renders.
final class FixtureScreen: NSScreen {
    let fixtureFrame: NSRect
    let fixtureName: String
    let fixtureNumber: UInt32

    init(name: String, number: UInt32, frame: NSRect) {
        fixtureFrame = frame
        fixtureName = name
        fixtureNumber = number
        super.init()
    }

    override var frame: NSRect { fixtureFrame }
    override var visibleFrame: NSRect { fixtureFrame }
    override var localizedName: String { fixtureName }
    override var backingScaleFactor: CGFloat { 2 }
    override var deviceDescription: [NSDeviceDescriptionKey: Any] {
        [NSDeviceDescriptionKey("NSScreenNumber"): NSNumber(value: fixtureNumber),
         .size: NSValue(size: fixtureFrame.size),
         .resolution: NSValue(size: NSSize(width: 144, height: 144))]
    }
}

enum FixtureDisplays {
    nonisolated(unsafe) static let builtIn = FixtureScreen(name: "Built-in Display", number: 9001,
                                       frame: NSRect(x: 0, y: 0, width: 1512, height: 982))
    nonisolated(unsafe) static let studio = FixtureScreen(name: "Studio Display", number: 9002,
                                      frame: NSRect(x: 1512, y: -100, width: 2560, height: 1440))
    nonisolated(unsafe) static let portrait = FixtureScreen(name: "Side Monitor", number: 9003,
                                        frame: NSRect(x: -1080, y: -400, width: 1080, height: 1920))

    /// The list `NSScreen.screens` returns while the swizzle is active.
    nonisolated(unsafe) static var current: [NSScreen] = [builtIn]
    /// Fixture "Space" per display: changing it changes the space key, like switching Spaces.
    nonisolated(unsafe) static var spaceIndex = 1

    static func desktopURL(for screen: NSScreen) -> URL? {
        guard let s = screen as? FixtureScreen else { return nil }
        return URL(fileURLWithPath: "/fixture/space-\(spaceIndex)/display-\(s.fixtureNumber).heic")
    }
}

/// Swaps `+[NSScreen screens]` and `-[NSWorkspace desktopImageURLForScreen:]` for
/// fixture versions while `body` runs (only around `SpaceMonitor` refreshes).
final class ScreenSwizzle: NSObject {
    @objc class func fixtureScreens() -> [NSScreen] { FixtureDisplays.current }
    @objc func fixtureDesktopImageURL(for screen: NSScreen) -> URL? { FixtureDisplays.desktopURL(for: screen) }

    @MainActor static func with<T>(_ screens: [NSScreen], _ body: () -> T) -> T {
        FixtureDisplays.current = screens
        let a = class_getClassMethod(NSScreen.self, #selector(getter: NSScreen.screens))!
        let b = class_getClassMethod(ScreenSwizzle.self, #selector(ScreenSwizzle.fixtureScreens))!
        let c = class_getInstanceMethod(NSWorkspace.self, #selector(NSWorkspace.desktopImageURL(for:)))!
        let d = class_getInstanceMethod(ScreenSwizzle.self, #selector(ScreenSwizzle.fixtureDesktopImageURL(for:)))!
        let origA = method_getImplementation(a), origC = method_getImplementation(c)
        method_setImplementation(a, method_getImplementation(b))
        method_setImplementation(c, method_getImplementation(d))
        defer {
            method_setImplementation(a, origA)
            method_setImplementation(c, origC)
        }
        return body()
    }
}

/// `SpaceMonitor` with fixture displays. Its 2 s poll only refreshes when a display
/// has no desktop URL, which the fixtures always provide, so it stays on fixtures.
@MainActor
func fixtureSpaceMonitor(_ screens: [NSScreen]) -> SpaceMonitor {
    ScreenSwizzle.with(screens) { SpaceMonitor() }
}

@MainActor
func fixtureSpaces(_ screens: [NSScreen]) -> [ScreenSpace] {
    screens.map {
        ScreenSpace(id: SpaceMonitor.displayID(for: $0), screen: $0,
                    desktopImageURL: FixtureDisplays.desktopURL(for: $0), displayName: $0.localizedName)
    }
}

// MARK: - Main bundle info (About shows the version from Info.plist, not the test runner's)

enum BundleInfoSwizzle {
    nonisolated(unsafe) static var info: [String: Any] = [:]

    /// Makes `Bundle.main.infoDictionary` return the app's Info.plist inside the test runner.
    static func install(appInfoPlist: URL) {
        guard info.isEmpty, let dict = NSDictionary(contentsOf: appInfoPlist) as? [String: Any] else { return }
        info = dict
        let method = class_getInstanceMethod(Bundle.self, #selector(getter: Bundle.infoDictionary))!
        typealias Getter = @convention(c) (AnyObject, Selector) -> NSDictionary?
        let original = unsafeBitCast(method_getImplementation(method), to: Getter.self)
        let block: @convention(block) (AnyObject) -> NSDictionary? = { bundle in
            if bundle === Bundle.main { return info as NSDictionary }
            return original(bundle, #selector(getter: Bundle.infoDictionary))
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
    }
}

// MARK: - Fixture videos

enum FixtureVideos {
    struct Spec { let name: String; let ext: String; let top: (CGFloat, CGFloat, CGFloat); let bottom: (CGFloat, CGFloat, CGFloat) }

    static let specs: [Spec] = [
        Spec(name: "Ocean Drift", ext: "mp4", top: (0.05, 0.42, 0.55), bottom: (0.02, 0.12, 0.25)),
        Spec(name: "Aurora Loop", ext: "mov", top: (0.20, 0.75, 0.62), bottom: (0.18, 0.10, 0.40)),
        Spec(name: "City Rain", ext: "mp4", top: (0.32, 0.36, 0.48), bottom: (0.08, 0.09, 0.14)),
        Spec(name: "Forest Mist", ext: "m4v", top: (0.55, 0.70, 0.52), bottom: (0.10, 0.25, 0.16)),
        Spec(name: "Dune Sunset", ext: "mp4", top: (0.96, 0.62, 0.35), bottom: (0.45, 0.18, 0.30)),
    ]

    /// Writes a 2.5 s, 320×180 H.264 gradient clip per spec (cached in `dir`).
    static func make(in dir: URL) async throws -> [String: URL] {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var out: [String: URL] = [:]
        for spec in specs {
            let url = dir.appendingPathComponent("\(spec.name).\(spec.ext)")
            if !FileManager.default.fileExists(atPath: url.path) {
                try await write(spec, to: url)
            }
            out[spec.name] = url
        }
        return out
    }

    private static func write(_ spec: Spec, to url: URL) async throws {
        let w = 320, h = 180, fps: Int32 = 10, frames = 25
        let type: AVFileType = spec.ext == "mov" ? .mov : (spec.ext == "m4v" ? .m4v : .mp4)
        let writer = try AVAssetWriter(outputURL: url, fileType: type)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h,
        ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        for f in 0..<frames {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            var pb: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
            guard let buffer = pb else { continue }
            CVPixelBufferLockBaseAddress(buffer, [])
            let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: w, height: h, bitsPerComponent: 8,
                                bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
            let colors = [CGColor(red: spec.top.0, green: spec.top.1, blue: spec.top.2, alpha: 1),
                          CGColor(red: spec.bottom.0, green: spec.bottom.1, blue: spec.bottom.2, alpha: 1)]
            let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1])!
            ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: CGFloat(h)), end: CGPoint(x: CGFloat(w), y: 0), options: [])
            // A soft moving "sun" so frames differ.
            let t = CGFloat(f) / CGFloat(frames)
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.18))
            ctx.fillEllipse(in: CGRect(x: 40 + t * 200, y: 60, width: 70, height: 70))
            CVPixelBufferUnlockBaseAddress(buffer, [])
            adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(f), timescale: fps))
        }
        input.markAsFinished()
        await writer.finishWriting()
        if writer.status != .completed { throw writer.error ?? CocoaError(.fileWriteUnknown) }
    }
}

// MARK: - Fixture logs

@MainActor
func seedFixtureLogs() {
    let store = LogStore.shared
    store.clear()
    store.add("Lively started (fixture session)", level: .info, category: "App")
    store.add("Detected 2 displays", level: .info, category: "Space")
    store.add("Assigned dynamic wallpaper to display 9001:…", level: .info, category: "Config")
    store.add("Resolved static via security-scoped bookmark", level: .debug, category: "Config")
    store.add("Battery at 41%, above threshold 35%", level: .info, category: "Power")
    store.add("Thumbnail generation failed: fixture clip has no frame at 1 s", level: .warning, category: "Preview")
    store.add("Playback failed: The file “City Rain.mp4” couldn’t be opened.", level: .error, category: "Wallpaper")
}
