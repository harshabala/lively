import AppKit
import AVFoundation
import Combine
import IOKit.ps

// MARK: - WallpaperSession

/// Encapsulates the WallpaperWindow + video player for one physical display.
/// Follows LiveDesk's proven pattern: plain NSView + AVPlayerLayer, no subclass.
///
/// Playback runs only while the controller wants it (`wantsPlayback`) *and*
/// the window is actually visible (not fully covered by full-screen or
/// maximised windows), so a hidden wallpaper stops decoding.
@MainActor
private final class WallpaperSession {
    let window: WallpaperWindow
    private let contentView: NSView
    private let playerLayer: AVPlayerLayer
    private var player: AVPlayer?
    private var itemObservers: [NSObjectProtocol] = []
    private var statusObservation: AnyCancellable?
    private var occlusionObservation: AnyCancellable?
    private(set) var currentURL: URL?
    /// URL that last failed to load; not retried until `retryFailedPlayback()`
    /// so a broken or unreachable file doesn't flash a black window on every sync.
    private var failedURL: URL?
    private var isReady = false
    private var wantsPlayback = false
    private var isOccluded = false
    private var hiddenByWindows: Bool { isOccluded && AppPreferences.shared.pauseDuringFullscreen }
    private var audioSettings: (isMuted: Bool, volume: Float) = (true, 0)
    /// Still frame shown while the player is released (cold pause).
    private let posterLayer = CALayer()
    private var hasPoster = false
    private var releaseTask: Task<Void, Never>?
    private var releaseGrace: Duration = ColdPausePolicy.occlusionGrace
    private var readyForDisplayObservation: AnyCancellable?
    private var onError: (@Sendable (Error) -> Void)?

    init(screen: NSScreen) {
        window = WallpaperWindow(screen: screen)
        
        // Create a plain NSView as the content view (no subclass)
        let localFrame = NSRect(origin: .zero, size: screen.frame.size)
        contentView = NSView(frame: localFrame)
        contentView.wantsLayer = true
        
        // Create AVPlayerLayer and add directly to the content view's layer
        playerLayer = AVPlayerLayer()
        playerLayer.videoGravity = .resizeAspectFill
        playerLayer.frame = contentView.bounds
        playerLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        contentView.layer!.addSublayer(playerLayer)
        posterLayer.frame = contentView.bounds
        posterLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        posterLayer.contentsGravity = .resizeAspectFill
        posterLayer.isHidden = true
        contentView.layer!.addSublayer(posterLayer)

        window.contentView = contentView

        occlusionObservation = NotificationCenter.default
            .publisher(for: NSWindow.didChangeOcclusionStateNotification, object: window)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.occlusionDidChange() }
    }

    /// Shows the window and plays (or crossfades to) the given video.
    func play(url: URL, wallpaper: DynamicWallpaper, screen: NSScreen, onError: @escaping @Sendable (Error) -> Void) {
        wantsPlayback = true
        self.onError = onError

        // Ensure the window matches the current screen frame (resolution /
        // arrangement changes arrive as a re-sync with the new NSScreen).
        let localFrame = NSRect(origin: .zero, size: screen.frame.size)
        if window.frame != screen.frame {
            window.setFrame(screen.frame, display: true)
        }
        contentView.frame = localFrame
        playerLayer.frame = localFrame
        posterLayer.frame = localFrame
        
        // Apply display settings. Stretch uses `.resize` so the frame fills the
        // display even when the aspect ratio does not match.
        let (videoGravity, contentsGravity) = WallpaperController.layerGravity(for: wallpaper.videoGravity)
        playerLayer.videoGravity = videoGravity
        posterLayer.contentsGravity = contentsGravity
        
        audioSettings = (wallpaper.isMuted, wallpaper.volume)
        if url == currentURL, player == nil, hasPoster {
            // Released (cold pause): rebuild only once decoding is wanted again.
            guard ColdPausePolicy.shouldRebuild(
                shouldDecode: WallpaperPlaybackPolicy.shouldDecode(wantsPlayback: wantsPlayback, isOccluded: hiddenByWindows),
                playerExists: false
            ) else { return }
            PerfSignposts.interval(PerfSignposts.playerBuild) {
                loadVideo(url: url, muted: wallpaper.isMuted, volume: wallpaper.volume, onError: onError)
            }
            return
        }
        if url == currentURL {
            player?.isMuted = wallpaper.isMuted
            player?.volume = wallpaper.volume
            applyAudioTrackPolicy()
            if isReady { window.show() }
            updatePlaybackRate()
            return
        }

        if url == failedURL {
            // Known-bad file: stay hidden (system wallpaper shows) until retried.
            return
        }

        currentURL = url
        failedURL = nil
        PerfSignposts.interval(PerfSignposts.playerBuild) {
            loadVideo(url: url, muted: wallpaper.isMuted, volume: wallpaper.volume, onError: onError)
        }
    }

    private func loadVideo(url: URL, muted: Bool, volume: Float, onError: @escaping @Sendable (Error) -> Void) {
        tearDownPlayer()

        let prefs = AppPreferences.shared
        let item = AVPlayerItem(url: url)
        let newPlayer = AVPlayer(playerItem: item)
        newPlayer.isMuted = muted
        newPlayer.volume = volume
        newPlayer.preventsDisplaySleepDuringVideoPlayback = false
        newPlayer.automaticallyWaitsToMinimizeStalling = false
        newPlayer.actionAtItemEnd = .pause

        applyPreferences(to: newPlayer, prefs: prefs)

        // Loop or freeze at end based on preference (captured for the observer).
        let loopMode = prefs.loopBehavior
        itemObservers.append(NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self, weak newPlayer] _ in
            MainActor.assumeIsolated {
                switch loopMode {
                case .loop:
                    newPlayer?.seek(to: .zero)
                    self?.updatePlaybackRate()
                case .playOnceFreeze:
                    newPlayer?.pause()
                }
            }
        })

        // Mid-playback I/O failure (e.g. the drive holding the file was ejected).
        itemObservers.append(NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] note in
            let error = note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
                ?? CocoaError(.fileReadUnknown)
            MainActor.assumeIsolated {
                self?.handleFailure(error, onError: onError)
            }
        })

        // KVO callbacks can fire on arbitrary queues. By using Combine, we ensure
        // the closure executes on the main thread and avoids @MainActor isolation crashes.
        statusObservation = item.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak item] status in
                guard let self else { return }
                switch status {
                case .readyToPlay:
                    self.isReady = true
                    self.applyAudioTrackPolicy()
                    // Only reveal the window once there is a frame to show, so a
                    // bad file never covers the desktop with a black window.
                    if self.wantsPlayback { self.window.show() }
                    self.updatePlaybackRate()
                    self.hidePosterWhenVideoCanDisplay()
                case .failed:
                    self.handleFailure(item?.error ?? CocoaError(.fileReadCorruptFile), onError: onError)
                default:
                    break
                }
            }

        // Connect player to layer; playback starts when the item is ready.
        playerLayer.player = newPlayer
        self.player = newPlayer
        updatePlaybackRate()
    }

    /// Muting alone keeps the soundtrack decoding; disable the audio tracks
    /// of a silent wallpaper so only video is decoded. Tracks are known once
    /// the item is ready, so this also runs from the status observer.
    private func applyAudioTrackPolicy() {
        guard let item = player?.currentItem else { return }
        let decodeAudio = WallpaperPlaybackPolicy.shouldDecodeAudio(
            isMuted: audioSettings.isMuted,
            volume: audioSettings.volume
        )
        for track in item.tracks where track.assetTrack?.mediaType == .audio {
            if track.isEnabled != decodeAudio { track.isEnabled = decodeAudio }
        }
    }

    private func handleFailure(_ error: Error, onError: @escaping @Sendable (Error) -> Void) {
        guard let url = currentURL else { return }
        LivelyLogger.wallpaper.error("Playback failed: \(error.localizedDescription)")
        failedURL = url
        currentURL = nil
        tearDownPlayer()
        clearPoster()
        window.orderOut(nil)
        onError(error)
    }

    /// Renders at a lower frame rate on battery when the video is faster than the chosen limit.
    private func applyFrameRateLimit(to item: AVPlayerItem?, prefs: AppPreferences) {
        guard let item else { return }
        guard let limit = prefs.batteryFrameRate.limit, PowerSourceMonitor.snapshot().isOnBattery else {
            item.videoComposition = nil
            return
        }
        // AVAsset is immutable once loaded; only its URL crosses into the task.
        guard let url = (item.asset as? AVURLAsset)?.url else { return }
        Task { @MainActor [weak item] in
            let asset = AVURLAsset(url: url)
            guard let track = try? await asset.loadTracks(withMediaType: .video).first,
                  let rate = try? await track.load(.nominalFrameRate), rate > limit + 1,
                  let composition = try? await AVMutableVideoComposition.videoComposition(withPropertiesOf: asset)
            else { return }
            composition.frameDuration = CMTime(value: 1, timescale: CMTimeScale(limit))
            composition.sourceTrackIDForFrameTiming = kCMPersistentTrackID_Invalid
            item?.videoComposition = composition
        }
    }

    private func applyPreferences(to player: AVPlayer, prefs: AppPreferences) {
        applyFrameRateLimit(to: player.currentItem, prefs: prefs)
        player.currentItem?.preferredPeakBitRate = max(0, prefs.playbackQuality.preferredPeakBitRate)

        // When hardware decoding is off, cap resolution as a software-friendly budget.
        if !prefs.hardwareDecoding {
            player.currentItem?.preferredMaximumResolution = CGSize(width: 1920, height: 1080)
        } else {
            let maxH = prefs.maxResolution.preferredMaxHeight
            if maxH > 0 {
                player.currentItem?.preferredMaximumResolution = CGSize(width: maxH * 16 / 9, height: maxH)
            } else {
                player.currentItem?.preferredMaximumResolution = .zero
            }
        }
    }

    func applyPlaybackPreferences(_ prefs: AppPreferences = .shared) {
        // Turning the full-screen pause on or off takes effect right away.
        updatePlaybackRate()
        guard let player else { return }
        applyPreferences(to: player, prefs: prefs)
    }

    /// Forces the next `play` call to rebuild the player (e.g. loop mode change).
    func invalidatePlayback() {
        currentURL = nil
    }

    /// Allows a previously failed file to be tried again (drive re-mounted, wake).
    func retryFailedPlayback() {
        failedURL = nil
    }

    /// Hides the window and stops playback.
    func hide() {
        wantsPlayback = false
        currentURL = nil
        cancelRelease()
        tearDownPlayer()
        clearPoster()
        window.orderOut(nil)
    }

    /// Final teardown when the display goes away or the app quits.
    func destroy() {
        hide()
        occlusionObservation?.cancel()
        occlusionObservation = nil
        window.close()
    }

    func pause(grace: Duration = ColdPausePolicy.occlusionGrace) {
        PerfSignposts.interval(PerfSignposts.pause) {
            wantsPlayback = false
            releaseGrace = grace
            updatePlaybackRate()
        }
    }

    func resume() {
        PerfSignposts.interval(PerfSignposts.resume) {
            wantsPlayback = true
            releaseGrace = ColdPausePolicy.occlusionGrace
            updatePlaybackRate()
        }
    }

    private func occlusionDidChange() {
        // Only trust occlusion while ordered in; orderOut also reports "hidden".
        guard window.isVisible else { return }
        let occluded = !window.occlusionState.contains(.visible)
        guard occluded != isOccluded else { return }
        isOccluded = occluded
        if player == nil, hasPoster, wantsPlayback, !occluded,
           let url = currentURL, let onError {
            // Uncovered while released: bring the decoder back.
            PerfSignposts.interval(PerfSignposts.playerBuild) {
                loadVideo(url: url, muted: audioSettings.isMuted, volume: audioSettings.volume, onError: onError)
            }
            return
        }
        updatePlaybackRate()
    }

    /// Single place that decides whether the decoder runs, and whether an
    /// idle player is kept or released after a grace period.
    private func updatePlaybackRate() {
        guard let player else { return }
        if WallpaperPlaybackPolicy.shouldDecode(wantsPlayback: wantsPlayback, isOccluded: hiddenByWindows) {
            cancelRelease()
            player.play()
        } else {
            player.pause()
            scheduleRelease()
        }
    }

    // MARK: Cold pause

    private func cancelRelease() {
        releaseTask?.cancel()
        releaseTask = nil
    }

    private func scheduleRelease() {
        guard releaseTask == nil, player != nil else { return }
        let grace = releaseGrace
        releaseTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: grace)
            guard !Task.isCancelled else { return }
            await self?.releasePlayer()
        }
    }

    /// Frees the decoder, queues and IOSurfaces while a still frame stays on
    /// screen. Keeps the player if no still frame could be captured.
    private func releasePlayer() async {
        guard let idlePlayer = player, let item = idlePlayer.currentItem else {
            releaseTask = nil
            return
        }
        let image = await Self.posterImage(for: item.asset, at: idlePlayer.currentTime())
        releaseTask = nil
        guard ColdPausePolicy.shouldRelease(
            shouldDecode: WallpaperPlaybackPolicy.shouldDecode(wantsPlayback: wantsPlayback, isOccluded: hiddenByWindows),
            playerExists: player === idlePlayer,
            hasPosterFrame: image != nil
        ), let image else { return }
        posterLayer.contents = image
        posterLayer.isHidden = false
        hasPoster = true
        tearDownPlayer()
    }

    /// At most 1080p: a full-resolution still on a 5K display would cost more
    /// memory than the player it replaces.
    private nonisolated static func posterImage(for asset: AVAsset, at time: CMTime) async -> CGImage? {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1920, height: 1080)
        return try? await generator.image(at: time).image
    }

    private func clearPoster() {
        readyForDisplayObservation?.cancel()
        readyForDisplayObservation = nil
        hasPoster = false
        posterLayer.contents = nil
        posterLayer.isHidden = true
    }

    /// Keeps the still until the rebuilt player has a frame, so resuming never flashes.
    private func hidePosterWhenVideoCanDisplay() {
        guard hasPoster else { return }
        if playerLayer.isReadyForDisplay { clearPoster(); return }
        guard readyForDisplayObservation == nil else { return }
        readyForDisplayObservation = playerLayer.publisher(for: \.isReadyForDisplay)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] ready in
                if ready { self?.clearPoster() }
            }
    }
    
    private func tearDownPlayer() {
        for observer in itemObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        itemObservers.removeAll()
        statusObservation?.cancel()
        statusObservation = nil
        isReady = false
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        playerLayer.player = nil
        player = nil
    }
}

// MARK: - BookmarkManager

@MainActor
private final class BookmarkManager {
    private let configStore: ConfigStore
    private var activeScopes: [String: URL] = [:]

    init(configStore: ConfigStore) {
        self.configStore = configStore
    }

    func urlForSpace(_ space: ScreenSpace, appearance: NSAppearance?) -> URL? {
        // Release scopes for other Spaces on the same display before starting a new one.
        let displayPrefix = "\(space.id):"
        for key in Array(activeScopes.keys) where key.hasPrefix(displayPrefix) && key != space.spaceKey {
            stopScope(for: key)
        }

        guard let url = configStore.resolvedURL(for: space.spaceKey, appearance: appearance) else {
            stopScope(for: space.spaceKey)
            return nil
        }
        startScope(for: space.spaceKey, url: url)
        return url
    }

    func stopScope(for spaceKey: String) {
        if let oldURL = activeScopes.removeValue(forKey: spaceKey) {
            oldURL.stopAccessingSecurityScopedResource()
            LivelyLogger.wallpaper.info("Security scope stopped")
        }
    }

    func stopScopes(withDisplayID displayID: String) {
        let prefix = "\(displayID):"
        for key in Array(activeScopes.keys) where key.hasPrefix(prefix) {
            stopScope(for: key)
        }
    }

    func stopAllScopes() {
        for key in Array(activeScopes.keys) {
            stopScope(for: key)
        }
    }

    private func startScope(for spaceKey: String, url: URL) {
        if let existing = activeScopes[spaceKey], existing == url {
            // Already scoped for this exact URL
            return
        }
        stopScope(for: spaceKey)
        let didStart = url.startAccessingSecurityScopedResource()
        if didStart {
            activeScopes[spaceKey] = url
            LivelyLogger.wallpaper.info("Security scope started")
        }
    }
}

// MARK: - WallpaperSessionManager

@MainActor
private final class WallpaperSessionManager {
    private var sessions: [String: WallpaperSession] = [:]

    var allSessions: [String: WallpaperSession] {
        sessions
    }

    func tearDownAll(bookmarkManager: BookmarkManager) {
        for (_, session) in sessions {
            session.destroy()
        }
        sessions.removeAll()
        bookmarkManager.stopAllScopes()
    }

    func retryFailedPlayback() {
        sessions.values.forEach { $0.retryFailedPlayback() }
    }

    func synchronize(
        to spaces: [ScreenSpace],
        appearance: NSAppearance,
        configStore: ConfigStore,
        bookmarkManager: BookmarkManager,
        isPaused: Bool,
        onPlaybackError: @escaping @Sendable (String, String) -> Void
    ) {
        let liveDisplayIDs = Set(spaces.map(\.id))

        // Always clean up sessions for displays that are no longer connected,
        // even when paused — a disconnected monitor should never keep a hidden window alive.
        for id in Array(sessions.keys) where !liveDisplayIDs.contains(id) {
            sessions.removeValue(forKey: id)?.destroy()
            bookmarkManager.stopScopes(withDisplayID: id)
            LivelyLogger.wallpaper.info("Display \(id) disconnected; wallpaper window released")
        }

        // While paused, skip playback updates; togglePause() will re-sync on resume.
        guard !isPaused else { return }

        for space in spaces {
            let session: WallpaperSession
            if let existing = sessions[space.id] {
                session = existing
            } else {
                session = WallpaperSession(screen: space.screen)
                sessions[space.id] = session
            }

            let spaceKey = space.spaceKey  // capture before Sendable closure
            let wallpaperConfig = configStore.configs[spaceKey]?.dynamicWallpaper ?? DynamicWallpaper()

            if let videoURL = bookmarkManager.urlForSpace(space, appearance: appearance) {
                session.play(
                    url: videoURL,
                    wallpaper: wallpaperConfig,
                    screen: space.screen,
                    onError: { error in
                        onPlaybackError(spaceKey, error.localizedDescription)
                    }
                )
            } else {
                bookmarkManager.stopScope(for: spaceKey)
                session.hide()
            }
        }
    }
}

// MARK: - WallpaperController

@MainActor
public final class WallpaperController: ObservableObject {

    // MARK: - Public State

    @Published public private(set) var isPaused = false
    /// True when playback is paused because the Mac is hot (serious or critical thermal state), not because of battery.
    @Published public private(set) var isThrottled = false
    /// True when wallpapers are paused due to battery policy (threshold or hard 10% floor).
    @Published public private(set) var isBatteryPaused = false
    /// Current battery charge 0–100 when available; nil on desktops without a battery.
    @Published public private(set) var batteryLevelPercent: Double?
    /// True when the Mac is drawing from battery.
    @Published public private(set) var isOnBattery = false
    /// True when pause was forced by the hard 10% floor (vs user threshold).
    @Published public private(set) var isForcedBatteryPause = false
    /// True while the system makes wallpapers invisible anyway (display or
    /// system sleep, screen lock, screen saver, fast user switch). Playback
    /// stops so the decoder doesn't run for nobody.
    @Published public private(set) var isSystemSuspended = false
    /// True while macOS Low Power Mode is on; wallpapers pause to save energy.
    @Published public private(set) var isLowPowerMode = false
    /// User chose Resume Anyway. Battery and Low Power Mode stay reported, but
    /// they do not halt playback until the energy condition clears.
    @Published public private(set) var isBatterySaverOverridden = false

    /// True when battery policy or Low Power Mode is actually holding playback.
    public var isEnergyPauseActive: Bool {
        !isBatterySaverOverridden && (isBatteryPaused || isLowPowerMode)
    }
    
    /// Bubbles up playback errors (spaceKey, Error message) to the UI
    public let playbackErrors = PassthroughSubject<(String, String), Never>()

    // MARK: - Private

    private let spaceMonitor: SpaceMonitor
    private let configStore: ConfigStore
    private let preferences: AppPreferences
    private let bookmarkManager: BookmarkManager
    private let sessionManager: WallpaperSessionManager
    private var cancellables = Set<AnyCancellable>()
    private var shuffleTimer: Timer?
    
    private var appearanceObserver: AnyCancellable?
    private var thermalStateObserver: AnyCancellable?
    private var powerSourceObserver: PowerSourceObserver?
    private var systemSuspension = SystemSuspension()

    // MARK: - Init

    public init(
        spaceMonitor: SpaceMonitor,
        configStore: ConfigStore,
        preferences: AppPreferences = .shared
    ) {
        self.spaceMonitor = spaceMonitor
        self.configStore = configStore
        self.preferences = preferences
        self.bookmarkManager = BookmarkManager(configStore: configStore)
        self.sessionManager = WallpaperSessionManager()
        
        let state = ProcessInfo.processInfo.thermalState
        self.isThrottled = state == .serious || state == .critical
        self.isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        let snap = PowerSourceMonitor.snapshot()
        self.isOnBattery = snap.isOnBattery
        self.batteryLevelPercent = snap.levelPercent
        let decision = Self.batteryPauseDecision(
            isOnBattery: snap.isOnBattery,
            level: snap.levelPercent,
            pauseEnabled: preferences.pauseOnBattery,
            threshold: preferences.batteryPauseThreshold
        )
        self.isBatteryPaused = decision.shouldPause
        self.isForcedBatteryPause = decision.isForcedFloor
        
        bind()
        setupAppearanceObserver()
        setupThermalStateObserver()
        setupBatteryMonitor()
        setupSystemStateObservers()
        observePreferences()
        // No timer at all unless Shuffle is on.
        preferences.$shuffleEnabled
            .removeDuplicates()
            .sink { [weak self] enabled in self?.setShuffleTimer(enabled) }
            .store(in: &cancellables)
    }

    // MARK: - Public Controls

    /// Tears down all sessions and releases security-scoped resources.
    /// Call from `applicationWillTerminate` before flushing config.
    public func tearDown() {
        shuffleTimer?.invalidate()
        shuffleTimer = nil
        sessionManager.tearDownAll(bookmarkManager: bookmarkManager)
        appearanceObserver?.cancel()
        appearanceObserver = nil
        thermalStateObserver?.cancel()
        thermalStateObserver = nil
        powerSourceObserver?.invalidate()
        powerSourceObserver = nil
        cancellables.removeAll()
    }

    private func setShuffleTimer(_ enabled: Bool) {
        shuffleTimer?.invalidate()
        shuffleTimer = nil
        guard enabled else { return }
        let timer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.shuffleIfNeeded(woke: false)
            }
        }
        // Lets macOS batch the wake-up with others.
        timer.tolerance = 10
        RunLoop.main.add(timer, forMode: .common)
        shuffleTimer = timer
    }

    /// Rotates assigned displays to another library wallpaper when Shuffle is due.
    private func shuffleIfNeeded(woke: Bool) {
        guard WallpaperShuffle.isDue(
            enabled: preferences.shuffleEnabled,
            cadence: preferences.shuffleCadence,
            lastShuffle: preferences.lastShuffleAt,
            now: Date(),
            woke: woke
        ) else { return }

        let library = WallpaperLibraryManager.shared
        let spaces = spaceMonitor.screenSpaces
        var currentIDs = Set<String>()
        for space in spaces {
            guard let url = configStore.resolvedURL(for: space.spaceKey, appearance: nil) else { continue }
            if let match = library.items.first(where: { library.fileURL(for: $0).path == url.path }) {
                currentIDs.insert(match.id)
            }
        }
        guard let next = WallpaperShuffle.pick(from: library.items, avoiding: currentIDs),
              let url = library.resolvedURL(for: next) else { return }

        let assigned = spaces.filter { configStore.configs[$0.spaceKey] != nil }
        let keys = (assigned.isEmpty ? spaces : assigned).map(\.spaceKey)
        guard !keys.isEmpty else { return }

        for key in keys {
            var wallpaper = configStore.configs[key]?.dynamicWallpaper ?? DynamicWallpaper()
            wallpaper.mode = .staticVideo
            wallpaper.staticURL = url
            configStore.assign(dynamicWallpaper: wallpaper, toSpaceKey: key)
        }
        preferences.noteShuffle(at: Date())
        LivelyLogger.wallpaper.info("Shuffled wallpaper across \(keys.count) display(s)")
    }

    public func togglePause() {
        isPaused.toggle()
        applyPlaybackState()
    }

    /// Play through the current battery or Low Power Mode pause. The override
    /// drops once the Mac is back on power and Low Power Mode is off, so the
    /// next energy pause can take effect again.
    public func resumeFromBatterySaver() {
        if isPaused { isPaused = false }
        isBatterySaverOverridden = true
        applyPlaybackState()
    }

    private var haltReason: PlaybackHaltReason? {
        PlaybackHaltPolicy.reason(
            isPaused: isPaused,
            isThrottled: isThrottled,
            isBatteryPaused: isBatteryPaused,
            isLowPowerMode: isLowPowerMode,
            isSystemSuspended: isSystemSuspended,
            ignoresEnergyPolicy: isBatterySaverOverridden
        )
    }

    /// Maps a wallpaper scale onto the player layer and the still-frame poster.
    nonisolated static func layerGravity(for gravity: VideoGravity) -> (AVLayerVideoGravity, CALayerContentsGravity) {
        switch gravity {
        case .fill:
            return (.resizeAspectFill, .resizeAspectFill)
        case .fit:
            return (.resizeAspect, .resizeAspect)
        case .stretch:
            return (.resize, .resize)
        }
    }

    private var shouldHaltPlayback: Bool { haltReason != nil }

    private func applyPlaybackState() {
        if let reason = haltReason {
            let grace = ColdPausePolicy.grace(for: reason)
            sessionManager.allSessions.values.forEach { $0.pause(grace: grace) }
        } else {
            // Re-sync rather than just resuming, so any config or space changes
            // that arrived while paused are picked up immediately.
            PerfSignposts.interval(PerfSignposts.resume) {
                synchronize(to: spaceMonitor.screenSpaces)
            }
        }
    }

    private func observePreferences() {
        preferences.$pauseOnBattery
            .combineLatest(preferences.$batteryPauseThreshold)
            .dropFirst()
            .sink { [weak self] _, _ in
                self?.refreshBatteryState()
            }
            .store(in: &cancellables)

        // Loop mode is captured when the player is created — full reload required.
        preferences.$loopBehavior
            .dropFirst()
            .removeDuplicates()
            .sink { [weak self] _ in
                guard let self else { return }
                self.sessionManager.allSessions.values.forEach { $0.invalidatePlayback() }
                if !self.shouldHaltPlayback {
                    self.synchronize(to: self.spaceMonitor.screenSpaces)
                }
            }
            .store(in: &cancellables)

        // Quality / decode budget can soft-apply without tearing down AVPlayers.
        preferences.$playbackQuality
            .combineLatest(preferences.$hardwareDecoding, preferences.$maxResolution, preferences.$pauseDuringFullscreen)
            .combineLatest(preferences.$batteryFrameRate)
            .dropFirst()
            // @Published fires before the value is stored; hop so sessions read the new one.
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _ in
                guard let self else { return }
                self.sessionManager.allSessions.values.forEach {
                    $0.applyPlaybackPreferences(self.preferences)
                }
            }
            .store(in: &cancellables)
    }

    private func setupBatteryMonitor() {
        // IOKit pushes power source changes (AC/battery, charge level), so no
        // polling timer wakes the app while it sits idle.
        powerSourceObserver = PowerSourceObserver { [weak self] in
            self?.refreshBatteryState()
        }
        // Also refresh when Low Power Mode changes (related power policy signal).
        NotificationCenter.default.publisher(for: Notification.Name("NSProcessInfoPowerStateDidChange"))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] (_: Notification) in
                self?.refreshBatteryState()
            }
            .store(in: &cancellables)
    }

    private func refreshBatteryState() {
        // Plugging in or unplugging changes the frame rate limit.
        if preferences.batteryFrameRate != .native {
            sessionManager.allSessions.values.forEach { $0.applyPlaybackPreferences(preferences) }
        }
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        if lowPower != isLowPowerMode {
            isLowPowerMode = lowPower
            LivelyLogger.wallpaper.info("Low Power Mode \(lowPower ? "on" : "off")")
            applyPlaybackState()
        }
        let snap = PowerSourceMonitor.snapshot()
        let decision = Self.batteryPauseDecision(
            isOnBattery: snap.isOnBattery,
            level: snap.levelPercent,
            pauseEnabled: preferences.pauseOnBattery,
            threshold: preferences.batteryPauseThreshold
        )

        // The Resume Anyway override lasts only for this energy episode.
        if isBatterySaverOverridden && !decision.shouldPause && !lowPower {
            isBatterySaverOverridden = false
        }

        let levelChanged = batteryLevelPercent != snap.levelPercent
        let onBatteryChanged = isOnBattery != snap.isOnBattery
        let pauseChanged = isBatteryPaused != decision.shouldPause
            || isForcedBatteryPause != decision.isForcedFloor

        if onBatteryChanged {
            isOnBattery = snap.isOnBattery
        }
        if levelChanged {
            batteryLevelPercent = snap.levelPercent
        }
        if isForcedBatteryPause != decision.isForcedFloor {
            isForcedBatteryPause = decision.isForcedFloor
        }

        guard pauseChanged || levelChanged || onBatteryChanged else { return }

        if pauseChanged {
            isBatteryPaused = decision.shouldPause
            applyPlaybackState()
            if decision.shouldPause {
                let pct = snap.levelPercent.map { String(format: "%.0f%%" , $0) } ?? "unknown"
                if decision.isForcedFloor {
                    LivelyLogger.wallpaper.info("Paused wallpapers — battery at \(pct) (hard floor 10%)")
                } else {
                    LivelyLogger.wallpaper.info("Paused wallpapers — battery at \(pct) (threshold \(Int(preferences.batteryPauseThreshold))%)")
                }
            } else {
                LivelyLogger.wallpaper.info("Resumed wallpapers — AC power or battery above threshold")
            }
        }
    }

    /// Battery pause policy:
    /// - On AC: never pause for battery.
    /// - On battery at/below 10%: always pause (forced floor).
    /// - On battery with "Pause on Battery" on: pause when level ≤ user threshold.
    nonisolated static func batteryPauseDecision(
        isOnBattery: Bool,
        level: Double?,
        pauseEnabled: Bool,
        threshold: Double
    ) -> (shouldPause: Bool, isForcedFloor: Bool) {
        guard isOnBattery else { return (false, false) }
        let floor = AppPreferences.forcedBatteryPausePercent
        let clampedThreshold = AppPreferences.clampThreshold(threshold)

        if let level {
            if level <= floor {
                return (true, true)
            }
            if pauseEnabled && level <= clampedThreshold {
                return (true, false)
            }
            return (false, false)
        }

        // Unknown level: if user enabled pause-on-battery, treat as pause while on battery.
        if pauseEnabled {
            return (true, false)
        }
        return (false, false)
    }

    // MARK: - System state (sleep, lock, screen saver, user switch)

    private func setupSystemStateObservers() {
        let workspace = NSWorkspace.shared.notificationCenter
        let observe: (NotificationCenter, Notification.Name, @escaping @MainActor () -> Void) -> Void = { [weak self] center, name, action in
            guard let self else { return }
            center.publisher(for: name)
                .receive(on: DispatchQueue.main)
                .sink { _ in action() }
                .store(in: &self.cancellables)
        }

        observe(workspace, NSWorkspace.screensDidSleepNotification) { [weak self] in
            guard let self, self.preferences.pauseWhenDisplaySleeps else { return }
            self.setSystemSuspension(.displaysAsleep, active: true)
        }
        observe(workspace, NSWorkspace.screensDidWakeNotification) { [weak self] in
            self?.setSystemSuspension(.displaysAsleep, active: false)
            self?.reconcileLockState()
        }
        observe(workspace, NSWorkspace.willSleepNotification) { [weak self] in
            self?.setSystemSuspension(.systemAsleep, active: true)
        }
        observe(workspace, NSWorkspace.didWakeNotification) { [weak self] in
            self?.systemDidWake()
        }
        observe(workspace, NSWorkspace.sessionDidResignActiveNotification) { [weak self] in
            self?.setSystemSuspension(.sessionInactive, active: true)
        }
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { [weak self] in
            self?.setSystemSuspension(.sessionInactive, active: false)
            self?.reconcileLockState()
        }
        // A re-inserted drive may bring back a file that failed to load.
        observe(workspace, NSWorkspace.didMountNotification) { [weak self] in
            self?.retryFailedPlayback()
        }

        // Lock / screen saver are only published as distributed notifications.
        let distributed = DistributedNotificationCenter.default()
        observe(distributed, Notification.Name("com.apple.screenIsLocked")) { [weak self] in
            self?.setSystemSuspension(.screenLocked, active: true)
        }
        observe(distributed, Notification.Name("com.apple.screenIsUnlocked")) { [weak self] in
            // A screen saver can't still be running once the user unlocked;
            // clearing it guards against a missed "didstop".
            self?.setSystemSuspension([.screenLocked: false, .screenSaver: false])
            self?.shuffleIfNeeded(woke: true)
        }
        observe(distributed, Notification.Name("com.apple.screensaver.didstart")) { [weak self] in
            self?.setSystemSuspension(.screenSaver, active: true)
        }
        observe(distributed, Notification.Name("com.apple.screensaver.didstop")) { [weak self] in
            self?.setSystemSuspension(.screenSaver, active: false)
        }
    }

    func setSystemSuspension(_ reason: SystemSuspensionReason, active: Bool) {
        setSystemSuspension([reason: active])
    }

    /// Applies several reason changes with a single playback update.
    func setSystemSuspension(_ changes: [SystemSuspensionReason: Bool]) {
        var flipped = false
        for (reason, active) in changes {
            flipped = systemSuspension.set(reason, active: active) || flipped
        }
        guard flipped else { return }
        let trigger = changes.map { "\($0.key.rawValue)=\($0.value)" }.sorted().joined(separator: ",")
        applySystemSuspension(trigger: trigger)
    }

    /// Distributed lock/unlock notifications can be missed around sleep and
    /// user switching; ask the window server so a lost "unlocked" can't leave
    /// wallpapers paused forever.
    private func reconcileLockState() {
        if Self.isScreenLockedNow() {
            setSystemSuspension(.screenLocked, active: true)
        } else {
            setSystemSuspension([.screenLocked: false, .screenSaver: false])
        }
    }

    nonisolated static func isScreenLockedNow() -> Bool {
        guard let info = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
        return (info["CGSSessionScreenIsLocked"] as? Bool) ?? false
    }

    func systemDidWake() {
        // AVPlayer can come back stalled after sleep; clear failures so files
        // on drives that re-mounted during wake get another try.
        sessionManager.retryFailedPlayback()
        if !Self.isScreenLockedNow() {
            systemSuspension.set(.screenLocked, active: false)
        }
        if systemSuspension.systemDidWake() || isSystemSuspended != systemSuspension.isSuspended {
            applySystemSuspension(trigger: "didWake")
        } else if !shouldHaltPlayback {
            synchronize(to: spaceMonitor.screenSpaces)
        }
        shuffleIfNeeded(woke: true)
    }

    private func applySystemSuspension(trigger: String) {
        isSystemSuspended = systemSuspension.isSuspended
        LivelyLogger.wallpaper.info("System suspension \(self.isSystemSuspended ? "on" : "off") (\(trigger))")
        applyPlaybackState()
    }

    private func retryFailedPlayback() {
        sessionManager.retryFailedPlayback()
        if !shouldHaltPlayback {
            synchronize(to: spaceMonitor.screenSpaces)
        }
    }

    // MARK: - Reactive Bindings

    private func bind() {
        // NOTE: never prune configs here. `screenSpaces` only describes the
        // *currently visible* Space on each *currently connected* display, so
        // assignments for other Spaces and unplugged monitors must survive.
        spaceMonitor.$screenSpaces
            .sink { [weak self] spaces in
                self?.synchronize(to: spaces)
            }
            .store(in: &cancellables)

        configStore.$configs
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    // An edited assignment (e.g. re-choosing the same file
                    // after fixing it) deserves a fresh attempt.
                    self?.sessionManager.retryFailedPlayback()
                    self?.spaceMonitor.refresh()
                }
            }
            .store(in: &cancellables)
    }
    
    private func setupAppearanceObserver() {
        // NSApp is nil in unit test contexts — skip observation
        guard let app = NSApp else { return }
        appearanceObserver = app.publisher(for: \.effectiveAppearance)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.spaceMonitor.refresh()
            }
    }

    private func setupThermalStateObserver() {
        thermalStateObserver = NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self = self else { return }
                let state = ProcessInfo.processInfo.thermalState
                let shouldThrottle = state == .serious || state == .critical
                if self.isThrottled != shouldThrottle {
                    self.isThrottled = shouldThrottle
                    self.applyPlaybackState()
                    if shouldThrottle {
                        LivelyLogger.wallpaper.info("Paused wallpapers — Mac running hot")
                    } else {
                        LivelyLogger.wallpaper.info("Resumed wallpapers — heat eased")
                    }
                }
            }
    }
    
    // MARK: - Security-Scoped Access (Balanced)
    // MARK: - Synchronization

    private func synchronize(to spaces: [ScreenSpace]) {
        // NSApp is nil in unit test contexts — can't create windows without a running application
        guard let app = NSApp else { return }
        PerfSignposts.interval(PerfSignposts.synchronize) {
            let appearance = app.effectiveAppearance
            sessionManager.synchronize(
                to: spaces,
                appearance: appearance,
                configStore: configStore,
                bookmarkManager: bookmarkManager,
                isPaused: shouldHaltPlayback,
                onPlaybackError: { [weak self] spaceKey, message in
                    Task { @MainActor in
                        self?.playbackErrors.send((spaceKey, message))
                    }
                }
            )
        }
    }
}

// MARK: - Power Source

/// Calls `onChange` on the main run loop whenever IOKit reports a power
/// source change. The run loop source retains the context box until
/// `invalidate()`, so the C callback never sees a freed object.
@MainActor
final class PowerSourceObserver {
    private final class Box {
        let onChange: @MainActor () -> Void
        init(_ onChange: @escaping @MainActor () -> Void) { self.onChange = onChange }
    }

    private var source: CFRunLoopSource?
    private var context: Unmanaged<Box>?

    init(onChange: @escaping @MainActor () -> Void) {
        let box = Unmanaged.passRetained(Box(onChange))
        guard let source = IOPSNotificationCreateRunLoopSource({ raw in
            guard let raw else { return }
            let box = Unmanaged<Box>.fromOpaque(raw).takeUnretainedValue()
            // Added to the main run loop below, so this runs on the main thread.
            MainActor.assumeIsolated { box.onChange() }
        }, box.toOpaque())?.takeRetainedValue() else {
            box.release()
            LivelyLogger.wallpaper.error("Power source notifications unavailable; battery pause updates on wake and Low Power Mode only")
            return
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.source = source
        self.context = box
    }

    var isActive: Bool { source != nil }

    func invalidate() {
        if let source {
            CFRunLoopSourceInvalidate(source)
        }
        source = nil
        context?.release()
        context = nil
    }
}

enum PowerSourceMonitor {
    struct Snapshot {
        var isOnBattery: Bool
        /// 0–100 when known.
        var levelPercent: Double?
    }

    static func snapshot() -> Snapshot {
        // Testing aid: LIVELY_SIMULATE_BATTERY=18 behaves like 18% on battery.
        if let raw = ProcessInfo.processInfo.environment["LIVELY_SIMULATE_BATTERY"], let level = Double(raw) {
            return Snapshot(isOnBattery: true, levelPercent: level)
        }
        guard
            let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef]
        else {
            return Snapshot(
                isOnBattery: ProcessInfo.processInfo.isLowPowerModeEnabled,
                levelPercent: nil
            )
        }

        var onBattery = false
        var level: Double?

        for source in list {
            guard
                let desc = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any]
            else { continue }

            if let state = desc[kIOPSPowerSourceStateKey] as? String,
               state == kIOPSBatteryPowerValue {
                onBattery = true
            }
            // Current capacity is typically 0–100 for internal batteries.
            if let capacity = desc[kIOPSCurrentCapacityKey] as? Int {
                level = Double(capacity)
            } else if let capacity = desc[kIOPSCurrentCapacityKey] as? Double {
                level = capacity
            }
        }

        if !onBattery && list.isEmpty {
            onBattery = ProcessInfo.processInfo.isLowPowerModeEnabled
        }

        return Snapshot(isOnBattery: onBattery, levelPercent: level)
    }
}
