import Foundation

/// A user-saved video kept in the library for reuse as a wallpaper.
public struct LibraryWallpaper: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var name: String
    /// Relative filename under the library directory (e.g. `{id}.mp4`).
    public let fileName: String
    public let addedAt: Date
    /// Filled in after the file is probed. Missing on indexes written before metadata existed.
    public var media: VideoMediaFacts?

    public init(id: String, name: String, fileName: String, addedAt: Date = Date(), media: VideoMediaFacts? = nil) {
        self.id = id
        self.name = name
        self.fileName = fileName
        self.addedAt = addedAt
        self.media = media
    }
}
