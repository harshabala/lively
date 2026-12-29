import Testing
@testable import LivelyCore
import Foundation

struct WallpaperShuffleTests {
    private func item(_ id: String) -> LibraryWallpaper {
        LibraryWallpaper(id: id, name: id, fileName: "\(id).mp4")
    }

    @Test func offNeverFires() {
        #expect(!WallpaperShuffle.isDue(
            enabled: false, cadence: .thirtyMinutes, lastShuffle: nil, now: Date(), woke: true
        ))
    }

    @Test func intervalWaitsUntilDue() {
        let now = Date()
        #expect(WallpaperShuffle.isDue(
            enabled: true, cadence: .thirtyMinutes, lastShuffle: nil, now: now, woke: false
        ))
        #expect(!WallpaperShuffle.isDue(
            enabled: true, cadence: .thirtyMinutes, lastShuffle: now, now: now.addingTimeInterval(60), woke: false
        ))
        #expect(WallpaperShuffle.isDue(
            enabled: true, cadence: .thirtyMinutes, lastShuffle: now, now: now.addingTimeInterval(30 * 60), woke: false
        ))
    }

    @Test func wakeCadenceOnlyFiresOnWake() {
        let now = Date()
        #expect(!WallpaperShuffle.isDue(
            enabled: true, cadence: .onWake, lastShuffle: nil, now: now, woke: false
        ))
        #expect(WallpaperShuffle.isDue(
            enabled: true, cadence: .onWake, lastShuffle: nil, now: now, woke: true
        ))
        #expect(!WallpaperShuffle.isDue(
            enabled: true, cadence: .onWake, lastShuffle: now, now: now.addingTimeInterval(1), woke: true
        ))
    }

    @Test func pickAvoidsWhatIsAlreadyShowing() {
        let items = [item("a"), item("b")]
        let picked = WallpaperShuffle.pick(from: items, avoiding: ["a"])
        #expect(picked?.id == "b")
    }

    @Test func summaryUsesDesignLabels() {
        let facts = VideoMediaFacts(width: 3840, height: 2160, frameRate: 59.94, bytes: 128 * 1_048_576)
        #expect(facts.summary == "4K · 60 fps · 128 MB")
        #expect(facts.rateLabel == "60 fps")
    }
}
