import Foundation

/// How often Shuffle replaces the wallpaper on assigned displays.
public enum ShuffleCadence: String, CaseIterable, Identifiable, Sendable {
    case thirtyMinutes
    case sixtyMinutes
    case daily
    case onWake

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .thirtyMinutes: return "Every 30 min"
        case .sixtyMinutes: return "Every 60 min"
        case .daily: return "Every day"
        case .onWake: return "On wake / unlock"
        }
    }

    public var interval: TimeInterval? {
        switch self {
        case .thirtyMinutes: return 30 * 60
        case .sixtyMinutes: return 60 * 60
        case .daily: return 24 * 60 * 60
        case .onWake: return nil
        }
    }
}

enum WallpaperShuffle {
    /// True when a shuffle should run now. Wake cadences only fire on wake.
    static func isDue(
        enabled: Bool,
        cadence: ShuffleCadence,
        lastShuffle: Date?,
        now: Date,
        woke: Bool
    ) -> Bool {
        guard enabled else { return false }
        if cadence == .onWake {
            guard woke else { return false }
            if let lastShuffle, now.timeIntervalSince(lastShuffle) < 5 { return false }
            return true
        }
        guard let interval = cadence.interval else { return false }
        guard let lastShuffle else { return true }
        return now.timeIntervalSince(lastShuffle) >= interval
    }

    /// Prefers a wallpaper that is not already showing. Falls back to any item.
    static func pick(from items: [LibraryWallpaper], avoiding currentIDs: Set<String>) -> LibraryWallpaper? {
        guard !items.isEmpty else { return nil }
        let unused = items.filter { !currentIDs.contains($0.id) }
        return (unused.isEmpty ? items : unused).randomElement()
    }
}
