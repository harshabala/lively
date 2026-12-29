import Foundation
import Combine
import CoreGraphics
import SwiftUI
import AppKit

/// Global app preferences persisted in UserDefaults.
///
/// Keeps Settings UI state out of `ConfigStore` (which owns per-Space wallpaper
/// assignments) so preference toggles stay lightweight and independent.
@MainActor
public final class AppPreferences: ObservableObject {
    public static let shared = AppPreferences(defaults: AppSupportPaths.perfUserDefaults())

    /// Hard floor: wallpapers always pause on battery at or below this level.
    nonisolated public static let forcedBatteryPausePercent: Double = 10
    /// User threshold range when "Pause on Battery" is enabled.
    nonisolated public static let batteryThresholdRange: ClosedRange<Double> = 10...100

    // MARK: - Appearance

    public enum AppAppearance: String, CaseIterable, Identifiable, Sendable {
        case system
        case light
        case dark

        public var id: String { rawValue }

        public var displayName: String {
            switch self {
            case .system: return "System"
            case .light: return "Light"
            case .dark: return "Dark"
            }
        }

        public var colorScheme: ColorScheme? {
            switch self {
            case .system: return nil
            case .light: return .light
            case .dark: return .dark
            }
        }
    }

    // MARK: - Playback quality

    public enum PlaybackQuality: String, CaseIterable, Identifiable, Sendable {
        case high
        case balanced
        case powerSaver

        public var id: String { rawValue }

        public var displayName: String {
            switch self {
            case .high: return "High Quality"
            case .balanced: return "Balanced"
            case .powerSaver: return "Power Saver"
            }
        }

        public var detail: String {
            switch self {
            case .high: return "Best image quality. Uses more CPU and battery."
            case .balanced: return "Good quality with moderate resource use."
            case .powerSaver: return "Lower bitrate for cooler, quieter playback."
            }
        }

        public var preferredPeakBitRate: Double {
            switch self {
            case .high: return 0
            case .balanced: return 8_000_000
            case .powerSaver: return 2_500_000
            }
        }
    }

    // MARK: - Loop behavior

    public enum LoopBehavior: String, CaseIterable, Identifiable, Sendable {
        case loop
        case playOnceFreeze

        public var id: String { rawValue }

        public var displayName: String {
            switch self {
            case .loop: return "Loop"
            case .playOnceFreeze: return "Play Once & Freeze"
            }
        }
    }

    // MARK: - Frame rate on battery

    public enum BatteryFrameRate: String, CaseIterable, Identifiable, Sendable {
        case native
        case fps60
        case fps30

        public var id: String { rawValue }

        public var displayName: String {
            switch self {
            case .native: return "Native"
            case .fps60: return "60 fps"
            case .fps30: return "30 fps"
            }
        }

        public var limit: Float? {
            switch self {
            case .native: return nil
            case .fps60: return 60
            case .fps30: return 30
            }
        }
    }

    // MARK: - Max decode resolution

    public enum MaxResolution: String, CaseIterable, Identifiable, Sendable {
        case matchSource
        case p1080
        case p4k

        public var id: String { rawValue }

        public var displayName: String {
            switch self {
            case .matchSource: return "Match Source"
            case .p1080: return "1080p"
            case .p4k: return "4K"
            }
        }

        public var preferredMaxHeight: CGFloat {
            switch self {
            case .matchSource: return 0
            case .p4k: return 2160
            case .p1080: return 1080
            }
        }
    }

    private enum Keys {
        static let schemaVersion = "prefs.schemaVersion"
        static let startMinimized = "prefs.startMinimized"
        static let pauseOnBattery = "prefs.pauseOnBattery"
        static let batteryPauseThreshold = "prefs.batteryPauseThreshold"
        static let checkForUpdates = "prefs.checkForUpdates"
        static let updateCheckOptInMigrated = "prefs.updateCheckOptInMigrated"
        static let playbackQuality = "prefs.playbackQuality"
        static let loopBehavior = "prefs.loopBehavior"
        static let hardwareDecoding = "prefs.hardwareDecoding"
        static let pauseDuringFullscreen = "prefs.pauseDuringFullscreen"
        static let pauseWhenDisplaySleeps = "prefs.pauseWhenDisplaySleeps"
        static let menuBarOnly = "prefs.menuBarOnly"
        static let batteryFrameRate = "prefs.batteryFrameRate"
        static let updateCheckDefaultOn = "prefs.updateCheckDefaultOn"
        static let maxResolution = "prefs.maxResolution"
        static let frameRateCapLegacy = "prefs.frameRateCap"
        static let appearance = "prefs.appearance"
        // First-run product coaching (product-review roadmap)
        static let hasCompletedWelcome = "prefs.hasCompletedWelcome"
        static let hasDismissedDisplaysTip = "prefs.hasDismissedDisplaysTip"
        static let hasSeenSpacesCoach = "prefs.hasSeenSpacesCoach"
        static let shuffleEnabled = "prefs.shuffleEnabled"
        static let shuffleCadence = "prefs.shuffleCadence"
        static let lastShuffleAt = "prefs.lastShuffleAt"
    }

    /// Bump when a stored preference changes meaning; add a step to `migrate`.
    /// 0 = stores written before versioning existed.
    nonisolated public static let currentSchemaVersion = 1

    private let defaults: UserDefaults

    @Published public var startMinimized: Bool {
        didSet { defaults.set(startMinimized, forKey: Keys.startMinimized) }
    }

    /// When true, pause wallpapers on battery once charge is at or below `batteryPauseThreshold`.
    /// Regardless of this toggle, wallpapers always pause at or below 10% on battery.
    @Published public var pauseOnBattery: Bool {
        didSet { defaults.set(pauseOnBattery, forKey: Keys.pauseOnBattery) }
    }

    /// User-chosen threshold (10–100). Clamped to `batteryThresholdRange`.
    @Published public var batteryPauseThreshold: Double {
        didSet {
            let clamped = Self.clampThreshold(batteryPauseThreshold)
            if clamped != batteryPauseThreshold {
                batteryPauseThreshold = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.batteryPauseThreshold)
        }
    }

    @Published public var checkForUpdates: Bool {
        didSet { defaults.set(checkForUpdates, forKey: Keys.checkForUpdates) }
    }

    @Published public var playbackQuality: PlaybackQuality {
        didSet { defaults.set(playbackQuality.rawValue, forKey: Keys.playbackQuality) }
    }

    @Published public var loopBehavior: LoopBehavior {
        didSet { defaults.set(loopBehavior.rawValue, forKey: Keys.loopBehavior) }
    }

    @Published public var hardwareDecoding: Bool {
        didSet { defaults.set(hardwareDecoding, forKey: Keys.hardwareDecoding) }
    }

    /// Stop decoding while a full-screen or covering window hides the wallpaper.
    @Published public var pauseDuringFullscreen: Bool {
        didSet { defaults.set(pauseDuringFullscreen, forKey: Keys.pauseDuringFullscreen) }
    }

    @Published public var pauseWhenDisplaySleeps: Bool {
        didSet { defaults.set(pauseWhenDisplaySleeps, forKey: Keys.pauseWhenDisplaySleeps) }
    }

    /// Keep Lively out of the Dock and the Command-Tab switcher.
    @Published public var menuBarOnly: Bool {
        didSet { defaults.set(menuBarOnly, forKey: Keys.menuBarOnly) }
    }

    @Published public var batteryFrameRate: BatteryFrameRate {
        didSet { defaults.set(batteryFrameRate.rawValue, forKey: Keys.batteryFrameRate) }
    }

    @Published public var maxResolution: MaxResolution {
        didSet { defaults.set(maxResolution.rawValue, forKey: Keys.maxResolution) }
    }

    @Published public var appearance: AppAppearance {
        didSet {
            defaults.set(appearance.rawValue, forKey: Keys.appearance)
            Self.applyAppAppearance(appearance)
        }
    }

    /// First-launch welcome sheet completed (dismiss or choose video).
    @Published public var hasCompletedWelcome: Bool {
        didSet { defaults.set(hasCompletedWelcome, forKey: Keys.hasCompletedWelcome) }
    }

    /// Inline Displays tip strip dismissed forever.
    @Published public var hasDismissedDisplaysTip: Bool {
        didSet { defaults.set(hasDismissedDisplaysTip, forKey: Keys.hasDismissedDisplaysTip) }
    }

    /// One-time “Switch Spaces…” coach after first wallpaper.
    @Published public var hasSeenSpacesCoach: Bool {
        didSet { defaults.set(hasSeenSpacesCoach, forKey: Keys.hasSeenSpacesCoach) }
    }

    /// When true, assigned displays rotate through the library on `shuffleCadence`.
    @Published public var shuffleEnabled: Bool {
        didSet { defaults.set(shuffleEnabled, forKey: Keys.shuffleEnabled) }
    }

    @Published public var shuffleCadence: ShuffleCadence {
        didSet { defaults.set(shuffleCadence.rawValue, forKey: Keys.shuffleCadence) }
    }

    @Published public private(set) var lastShuffleAt: Date?

    public func noteShuffle(at date: Date) {
        lastShuffleAt = date
        defaults.set(date.timeIntervalSince1970, forKey: Keys.lastShuffleAt)
    }

    /// Menu label. "Off" when shuffle is disabled; otherwise the cadence title.
    public var shuffleMenuTitle: String {
        shuffleEnabled ? shuffleCadence.title : "Off"
    }

    public init(defaults: UserDefaults = AppSupportPaths.perfUserDefaults()) {
        self.defaults = defaults

        func seedDefault(_ key: String, _ value: Any) {
            if defaults.object(forKey: key) == nil { defaults.set(value, forKey: key) }
        }
        seedDefault(Keys.startMinimized, true)
        seedDefault(Keys.pauseOnBattery, true)
        seedDefault(Keys.hardwareDecoding, true)
        seedDefault(Keys.pauseDuringFullscreen, true)
        seedDefault(Keys.pauseWhenDisplaySleeps, true)
        seedDefault(Keys.menuBarOnly, true)
        seedDefault(Keys.batteryPauseThreshold, 35.0)
        seedDefault(Keys.shuffleEnabled, false)
        seedDefault(Keys.shuffleCadence, ShuffleCadence.thirtyMinutes.rawValue)
        // The GitHub update check is opt-in (README privacy promise). Builds up
        // to 1.2.0 wrote `true` here as a default on first launch, which is
        // indistinguishable from an explicit opt-in, so reset it once.
        if !defaults.bool(forKey: Keys.updateCheckOptInMigrated) {
            defaults.set(false, forKey: Keys.checkForUpdates)
            defaults.set(true, forKey: Keys.updateCheckOptInMigrated)
        }

        Self.migrate(defaults)

        // Update checks are now on by default. Switch existing installs on once;
        // turning it off afterwards sticks.
        if !defaults.bool(forKey: Keys.updateCheckDefaultOn) {
            defaults.set(true, forKey: Keys.checkForUpdates)
            defaults.set(true, forKey: Keys.updateCheckDefaultOn)
        }
        self.startMinimized = defaults.bool(forKey: Keys.startMinimized)
        self.pauseOnBattery = defaults.bool(forKey: Keys.pauseOnBattery)
        self.checkForUpdates = defaults.bool(forKey: Keys.checkForUpdates)
        self.hardwareDecoding = defaults.bool(forKey: Keys.hardwareDecoding)
        self.pauseDuringFullscreen = defaults.bool(forKey: Keys.pauseDuringFullscreen)
        self.pauseWhenDisplaySleeps = defaults.bool(forKey: Keys.pauseWhenDisplaySleeps)
        self.menuBarOnly = defaults.bool(forKey: Keys.menuBarOnly)
        self.batteryFrameRate = defaults.string(forKey: Keys.batteryFrameRate).flatMap(BatteryFrameRate.init) ?? .native
        self.batteryPauseThreshold = Self.clampThreshold(defaults.double(forKey: Keys.batteryPauseThreshold))
        self.hasCompletedWelcome = defaults.bool(forKey: Keys.hasCompletedWelcome)
        self.hasDismissedDisplaysTip = defaults.bool(forKey: Keys.hasDismissedDisplaysTip)
        self.hasSeenSpacesCoach = defaults.bool(forKey: Keys.hasSeenSpacesCoach)

        let qualityRaw = defaults.string(forKey: Keys.playbackQuality) ?? PlaybackQuality.high.rawValue
        self.playbackQuality = PlaybackQuality(rawValue: qualityRaw) ?? .high

        let loopRaw = defaults.string(forKey: Keys.loopBehavior) ?? LoopBehavior.loop.rawValue
        self.loopBehavior = LoopBehavior(rawValue: loopRaw) ?? .loop

        let resRaw = defaults.string(forKey: Keys.maxResolution)
            ?? defaults.string(forKey: Keys.frameRateCapLegacy)
            ?? MaxResolution.matchSource.rawValue
        let normalized: String = {
            switch resRaw {
            case "fps30": return MaxResolution.p1080.rawValue
            case "fps60": return MaxResolution.p4k.rawValue
            default: return resRaw
            }
        }()
        self.maxResolution = MaxResolution(rawValue: normalized) ?? .matchSource

        let cadenceRaw = defaults.string(forKey: Keys.shuffleCadence) ?? ShuffleCadence.thirtyMinutes.rawValue
        self.shuffleCadence = ShuffleCadence(rawValue: cadenceRaw) ?? .thirtyMinutes
        self.shuffleEnabled = defaults.bool(forKey: Keys.shuffleEnabled)
        let storedShuffle = defaults.double(forKey: Keys.lastShuffleAt)
        self.lastShuffleAt = storedShuffle > 0 ? Date(timeIntervalSince1970: storedShuffle) : nil

        let appearanceRaw = defaults.string(forKey: Keys.appearance) ?? AppAppearance.system.rawValue
        self.appearance = AppAppearance(rawValue: appearanceRaw) ?? .system
        Self.applyAppAppearance(self.appearance)
    }

    /// Restores every user-facing preference to its shipped default (used by
    /// Settings ▸ Reset Data). Onboarding flags are kept so the welcome sheet
    /// doesn't reappear.
    public func resetToDefaults() {
        startMinimized = true
        pauseOnBattery = true
        batteryPauseThreshold = 35
        checkForUpdates = true
        playbackQuality = .high
        loopBehavior = .loop
        hardwareDecoding = true
        pauseDuringFullscreen = true
        pauseWhenDisplaySleeps = true
        menuBarOnly = true
        batteryFrameRate = .native
        maxResolution = .matchSource
        appearance = .system
        shuffleEnabled = false
        shuffleCadence = .thirtyMinutes
        lastShuffleAt = nil
        defaults.removeObject(forKey: Keys.frameRateCapLegacy)
    }

    /// Runs once-per-version upgrades. Existing steps are idempotent so a store
    /// that predates versioning (0) is upgraded exactly like any other.
    nonisolated static func migrate(_ defaults: UserDefaults) {
        let stored = defaults.integer(forKey: Keys.schemaVersion)
        guard stored < currentSchemaVersion else { return }
        // v0 -> v1: the legacy frame-rate cap became "max resolution".
        // The value mapping lives in init; only record the version here.
        defaults.set(currentSchemaVersion, forKey: Keys.schemaVersion)
    }

    nonisolated public static func clampThreshold(_ value: Double) -> Double {
        min(max(value, batteryThresholdRange.lowerBound), batteryThresholdRange.upperBound)
    }

    /// Applies NSApp appearance for popover + menu-bar hosting consistency.
    public static func applyAppAppearance(_ appearance: AppAppearance) {
        guard NSApp != nil else { return }
        switch appearance {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}
