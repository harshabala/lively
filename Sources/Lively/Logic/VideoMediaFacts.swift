import AVFoundation
import Foundation

/// Resolution, frame rate, and file size for a library video.
public struct VideoMediaFacts: Codable, Equatable, Sendable {
    public var width: Int
    public var height: Int
    public var frameRate: Double
    public var bytes: Int64

    public init(width: Int, height: Int, frameRate: Double, bytes: Int64) {
        self.width = width
        self.height = height
        self.frameRate = frameRate
        self.bytes = bytes
    }

    /// Library card line, e.g. "4K · 60 fps · 128 MB".
    public var summary: String {
        var parts: [String] = []
        if let label = resolutionLabel { parts.append(label) }
        if frameRate > 1 { parts.append("\(Int(frameRate.rounded())) fps") }
        if let size = byteLabel { parts.append(size) }
        return parts.joined(separator: " · ")
    }

    /// Inspector suffix, e.g. "60 fps".
    public var rateLabel: String? {
        frameRate > 1 ? "\(Int(frameRate.rounded())) fps" : nil
    }

    private var resolutionLabel: String? {
        let longEdge = max(width, height)
        guard longEdge > 0 else { return nil }
        if longEdge >= 3800 { return "4K" }
        if longEdge >= 2500 { return "1440p" }
        if longEdge >= 1900 { return "1080p" }
        if longEdge >= 1200 { return "720p" }
        return "\(width) × \(height)"
    }

    private var byteLabel: String? {
        guard bytes > 0 else { return nil }
        let mb = Double(bytes) / 1_048_576
        if mb >= 1024 {
            return String(format: "%.1f GB", mb / 1024)
        }
        return "\(Int(mb.rounded())) MB"
    }
}

enum VideoMediaProbe {
    static func facts(for url: URL) async -> VideoMediaFacts? {
        let asset = AVURLAsset(url: url)
        guard let track = try? await asset.loadTracks(withMediaType: .video).first else { return nil }
        let size = (try? await track.load(.naturalSize)) ?? .zero
        let transform = (try? await track.load(.preferredTransform)) ?? .identity
        let transformed = size.applying(transform)
        let width = Int(abs(transformed.width).rounded())
        let height = Int(abs(transformed.height).rounded())
        let rate = (try? await track.load(.nominalFrameRate)) ?? 0
        let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        guard width > 0 || height > 0 || rate > 1 || bytes > 0 else { return nil }
        return VideoMediaFacts(width: width, height: height, frameRate: Double(rate), bytes: bytes)
    }
}
