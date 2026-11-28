import AppKit
import Foundation
import Diagnostics

public struct NowPlayingSnapshot: Sendable {
    public let title: String
    public let artist: String
    public let album: String
    public let appName: String
    public let duration: Double
    public let elapsedTime: Double
    public let rate: Double
    public let timestamp: TimeInterval
    public let artData: Data?

    public init(
        title: String = "",
        artist: String = "",
        album: String = "",
        appName: String = "",
        duration: Double = 0.0,
        elapsedTime: Double = 0.0,
        rate: Double = 0.0,
        timestamp: TimeInterval = 0.0,
        artData: Data? = nil
    ) {
        self.title = title
        self.artist = artist
        self.album = album
        self.appName = appName
        self.duration = duration
        self.elapsedTime = elapsedTime
        self.rate = rate
        self.timestamp = timestamp
        self.artData = artData
    }
}

private struct MediaHelperUpdate: Decodable, Sendable {
    let active: Bool?
    let state: Int?
    let rate: Double?
    let app: String?
    let bundle: String?
    let parentBundle: String?
    let pid: Int32?
    let title: String?
    let artist: String?
    let album: String?
    let duration: Double?
    let elapsed: Double?
    let ts: Double?
    let artKey: String?
    let artBase64: String?
}

private struct CachedRecentTrack: Codable, Sendable {
    let title: String
    let artist: String
    let album: String
    let appName: String
    let bundleIdentifier: String
    let parentBundleIdentifier: String
    let duration: TimeInterval
    let elapsedTime: TimeInterval
}

public extension Notification.Name {
    static let mediaPlaybackStateDidChange = Notification.Name("com.dynamicnotch.mediaPlaybackStateDidChange")
}

@MainActor
@Observable
public final class MediaSessionMonitor {
    public static let shared = MediaSessionMonitor()

    public var title: String = ""
    public var artist: String = ""
    public var album: String = ""
    public var appName: String = ""
    public var bundleIdentifier: String = ""
    public var parentBundleIdentifier: String = ""
    public var clientPID: Int32 = 0
    public var albumArtwork: NSImage? = nil
    public var isPlaying: Bool = false {
        didSet {
            if oldValue != isPlaying {
                NotificationCenter.default.post(name: .mediaPlaybackStateDidChange, object: self)
            }
        }
    }
    public var playbackProgress: Double = 0.0  // 0.0 ... 1.0
    public var duration: TimeInterval = 0.0
    public var elapsedTime: TimeInterval = 0.0
    public var playbackRate: Double = 0.0

    public var formattedElapsedTime: String {
        formatTime(elapsedTime)
    }

    public var formattedDuration: String {
        formatTime(duration)
    }

    // Internal state for smooth real-time elapsed calculation between MediaRemote snapshots
    private var snapshotElapsed: TimeInterval = 0.0
    private var snapshotDate: Date = Date()
    private var lastArtKey: String = ""
    private var receivedHelperSnapshot: Bool = false
    private var hasActiveSystemMusicClient: Bool = false
    private var isSystemNowPlayingBrowser: Bool = false
    private var lastCachedTrack: CachedRecentTrack? = nil

    private var isMonitoring: Bool = false
    private var tickerTask: Task<Void, Never>? = nil
    private var restartTask: Task<Void, Never>? = nil
    private let helperHolder = HelperProcessHolder()
    private let log = AppLogger(category: "MediaFeature")

    private static let cachedTrackDefaultsKey = "com.dynamicnotch.media.lastPlayedTrack"

    // Dynamic MediaRemote bindings (commands & seeking work directly in-process)
    private typealias MRMediaRemoteSendCommandFunction = @convention(c) (Int32, AnyObject?) -> Bool
    private typealias MRMediaRemoteSetElapsedTimeFunction = @convention(c) (Double) -> Void

    private var mrSendCommand: MRMediaRemoteSendCommandFunction?
    private var mrSetElapsedTime: MRMediaRemoteSetElapsedTimeFunction?

    public init() {
        loadMediaRemoteSymbols()
        loadCachedRecentTrack()
    }

    deinit {
        helperHolder.terminate()
    }

    private func loadMediaRemoteSymbols() {
        if let handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW) {
            if let cmdSym = dlsym(handle, "MRMediaRemoteSendCommand") {
                mrSendCommand = unsafeBitCast(cmdSym, to: MRMediaRemoteSendCommandFunction.self)
            }
            if let seekSym = dlsym(handle, "MRMediaRemoteSetElapsedTime") {
                mrSetElapsedTime = unsafeBitCast(seekSym, to: MRMediaRemoteSetElapsedTimeFunction.self)
            }
            log.info("MediaRemote command/seek symbols loaded")
        } else {
            log.warning("MediaRemote framework could not be loaded directly")
        }
    }

    public func startMonitoring() {
        guard !isMonitoring else { return }
        isMonitoring = true

        launchMediaRemoteHelper()
        startProgressTicker()

        // Warm up from Apple Music / Spotify or library recent track if needed
        Task { [weak self] in
            guard let self else { return }
            await self.refreshFromAppleScript(allowOverride: false)
            if self.title.isEmpty {
                await self.fetchMostRecentLibraryTrack()
            }
        }

        log.info("MediaSessionMonitor started")
    }

    public func stopMonitoring() {
        isMonitoring = false
        tickerTask?.cancel()
        tickerTask = nil
        restartTask?.cancel()
        restartTask = nil
        terminateHelper()
        log.info("MediaSessionMonitor stopped")
    }

    // MARK: - Recently Played Cache (UserDefaults + Caches artwork)

    private var cachedArtworkURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("com.dynamicnotch.app", isDirectory: true)
            .appendingPathComponent("last_media_artwork.dat")
    }

    private func loadCachedRecentTrack() {
        guard let data = UserDefaults.standard.data(forKey: Self.cachedTrackDefaultsKey),
              let cached = try? JSONDecoder().decode(CachedRecentTrack.self, from: data),
              !cached.title.isEmpty else {
            return
        }

        self.lastCachedTrack = cached
        self.title = cached.title
        self.artist = cached.artist
        self.album = cached.album
        self.appName = cached.appName
        self.bundleIdentifier = cached.bundleIdentifier
        self.parentBundleIdentifier = cached.parentBundleIdentifier
        self.duration = cached.duration
        self.elapsedTime = cached.elapsedTime
        self.snapshotElapsed = cached.elapsedTime
        self.playbackProgress = cached.duration > 0 ? min(1.0, max(0.0, cached.elapsedTime / cached.duration)) : 0.0
        self.isPlaying = false
        self.playbackRate = 0.0

        if let artURL = cachedArtworkURL, let artData = try? Data(contentsOf: artURL), let img = NSImage(data: artData) {
            self.albumArtwork = img
        }
    }

    private func saveCachedRecentTrack(artworkData: Data? = nil) {
        guard !title.isEmpty,
              !Self.isBrowserClient(bundleIdentifier: bundleIdentifier, parentBundleIdentifier: parentBundleIdentifier, appName: appName) else {
            return
        }

        let cached = CachedRecentTrack(
            title: title,
            artist: artist,
            album: album,
            appName: appName,
            bundleIdentifier: bundleIdentifier,
            parentBundleIdentifier: parentBundleIdentifier,
            duration: duration,
            elapsedTime: elapsedTime
        )
        self.lastCachedTrack = cached

        if let encoded = try? JSONEncoder().encode(cached) {
            UserDefaults.standard.set(encoded, forKey: Self.cachedTrackDefaultsKey)
        }

        if let artworkData, let artURL = cachedArtworkURL {
            try? FileManager.default.createDirectory(at: artURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? artworkData.write(to: artURL, options: .atomic)
        }
    }

    private func restoreLastMusicTrackAsPaused() {
        self.isPlaying = false
        self.playbackRate = 0.0

        if !self.title.isEmpty {
            // Keep current music details visible in paused state
            return
        }

        if let cached = lastCachedTrack {
            self.title = cached.title
            self.artist = cached.artist
            self.album = cached.album
            self.appName = cached.appName
            self.bundleIdentifier = cached.bundleIdentifier
            self.parentBundleIdentifier = cached.parentBundleIdentifier
            self.clientPID = 0
            self.duration = cached.duration
            self.elapsedTime = cached.elapsedTime
            self.snapshotElapsed = cached.elapsedTime
            self.playbackProgress = cached.duration > 0 ? min(1.0, max(0.0, cached.elapsedTime / cached.duration)) : 0.0
            if self.albumArtwork == nil, let artURL = cachedArtworkURL, let artData = try? Data(contentsOf: artURL), let img = NSImage(data: artData) {
                self.albumArtwork = img
            }
        }
    }

    // MARK: - Live Progress Ticker

    private func startProgressTicker() {
        tickerTask?.cancel()
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self, !Task.isCancelled else { break }
                self.updateLiveElapsed()
            }
        }
    }

    private func updateLiveElapsed() {
        guard isPlaying, duration > 0 else { return }
        let rate = playbackRate > 0 ? playbackRate : 1.0
        let delta = max(0, Date().timeIntervalSince(snapshotDate)) * rate
        let computed = min(duration, max(0, snapshotElapsed + delta))
        self.elapsedTime = computed
        self.playbackProgress = min(1.0, max(0.0, computed / duration))
    }

    // MARK: - Persistent JXA MediaRemote Observer
    // On macOS 15.4+, direct calls to MRMediaRemoteGetNowPlayingInfo from third-party app bundles
    // are denied with Error 35, whereas macOS's Apple-signed `/usr/bin/osascript -l JavaScript`
    // has system Now Playing visibility across Spotify, Apple Music, Podcasts, etc.

    private func terminateHelper() {
        helperHolder.terminate()
    }

    private func launchMediaRemoteHelper() {
        terminateHelper()
        guard isMonitoring else { return }

        let parentPID = ProcessInfo.processInfo.processIdentifier
        let script = """
        ObjC.import("Foundation");
        ObjC.bindFunction("getppid", ["int", []]);
        $.NSBundle.bundleWithPath("/System/Library/PrivateFrameworks/MediaRemote.framework").load;

        var stdoutHandle = $.NSFileHandle.fileHandleWithStandardOutput;
        function emit(obj) {
            var line = JSON.stringify(obj) + "\\n";
            var data = $(line).dataUsingEncoding($.NSUTF8StringEncoding);
            stdoutHandle.writeData(data);
        }

        var cfg = $.NSClassFromString("MRNowPlayingControllerConfiguration").alloc.initWithDestination(
            $.NSClassFromString("MRDestination").localDestination
        );
        cfg.requestPlaybackQueue = true;
        cfg.requestPlaybackState = true;
        cfg.requestClientProperties = true;

        var pqReq = $.NSClassFromString("MRPlaybackQueueRequest").alloc.initWithRange($.NSMakeRange(0, 1));
        pqReq.artworkWidth = 600;
        pqReq.artworkHeight = 600;
        pqReq.includeMetadata = true;
        cfg.playbackQueueRequest = pqReq;

        var ctrl = $.NSClassFromString("MRNowPlayingController").alloc.initWithConfiguration(cfg);
        ctrl.beginLoadingUpdates;

        var lastSig = "";
        var lastArtKey = "";
        var wasActive = false;

        while (true) {
            $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.35));
            if ($.getppid() !== \(parentPID)) {
                break;
            }

            var resp = ctrl.response;
            if (!resp || resp.isNil()) {
                if (wasActive) {
                    emit({ active: false });
                    wasActive = false;
                    lastSig = "";
                    lastArtKey = "";
                }
                continue;
            }

            var state = resp.playbackState;
            var rate = resp.playbackRate || 0;
            var cp = resp.clientProperties;
            var app = (cp && !cp.isNil() && cp.displayName) ? ObjC.unwrap(cp.displayName) : "";
            var bundle = (cp && !cp.isNil() && cp.bundleIdentifier) ? ObjC.unwrap(cp.bundleIdentifier) : "";
            var parentBundle = (cp && !cp.isNil() && cp.parentApplicationBundleIdentifier) ? ObjC.unwrap(cp.parentApplicationBundleIdentifier) : "";
            var clientPid = (cp && !cp.isNil()) ? Number(cp.processIdentifier || 0) : 0;

            var q = resp.playbackQueue;
            var title = "";
            var artist = "";
            var album = "";
            var duration = 0;
            var elapsed = 0;
            var ts = 0;
            var artId = "";
            var artLen = 0;
            var artDataObj = null;

            if (q && !q.isNil() && q.contentItems && q.contentItems.count > 0) {
                var it = q.contentItems.objectAtIndex(0);
                var info = ObjC.deepUnwrap(it.nowPlayingInfo) || {};
                title = info["kMRMediaRemoteNowPlayingInfoTitle"] || "";
                artist = info["kMRMediaRemoteNowPlayingInfoArtist"] || "";
                album = info["kMRMediaRemoteNowPlayingInfoAlbum"] || "";
                duration = Number(info["kMRMediaRemoteNowPlayingInfoDuration"] || 0);
                elapsed = Number(info["kMRMediaRemoteNowPlayingInfoElapsedTime"] || 0);
                var tsObj = info["kMRMediaRemoteNowPlayingInfoTimestamp"];
                if (tsObj instanceof Date) {
                    ts = tsObj.getTime() / 1000.0;
                }
                artId = info["kMRMediaRemoteNowPlayingInfoArtworkIdentifier"] || "";
                if (it.artwork && !it.artwork.isNil() && it.artwork.imageData && !it.artwork.imageData.isNil()) {
                    artDataObj = it.artwork.imageData;
                    artLen = Number(artDataObj.length);
                }
            }

            if (!title && state !== 1) {
                if (wasActive) {
                    emit({ active: false });
                    wasActive = false;
                    lastSig = "";
                    lastArtKey = "";
                }
                continue;
            }

            wasActive = true;
            var artKey = (artId ? artId : (title + "|" + artist)) + "|" + artLen;
            var sig = [state, rate, app, bundle, parentBundle, clientPid, title, artist, album, duration.toFixed(2), elapsed.toFixed(2), ts.toFixed(2), artKey].join("||");

            if (sig === lastSig) {
                continue;
            }
            lastSig = sig;

            var payload = {
                active: true,
                state: state,
                rate: rate,
                app: app,
                bundle: bundle,
                parentBundle: parentBundle,
                pid: clientPid,
                title: title,
                artist: artist,
                album: album,
                duration: duration,
                elapsed: elapsed,
                ts: ts,
                artKey: artKey
            };

            if (artKey !== lastArtKey && artDataObj && artLen > 0) {
                payload.artBase64 = artDataObj.base64EncodedStringWithOptions(0).js;
                lastArtKey = artKey;
            } else if (artLen === 0 && lastArtKey !== "") {
                lastArtKey = "";
                payload.artBase64 = "";
            }

            emit(payload);
        }
        """

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        proc.arguments = ["-l", "JavaScript", "-e", script]

        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = FileHandle.nullDevice

        let streamBuffer = LineStreamBuffer()
        let decoder = JSONDecoder()

        outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                return
            }

            let lines = streamBuffer.appendAndExtractLines(chunk)
            for line in lines {
                if let update = try? decoder.decode(MediaHelperUpdate.self, from: line) {
                    Task { @MainActor [weak self] in
                        self?.applyHelperUpdate(update)
                    }
                }
            }
        }

        proc.terminationHandler = { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isMonitoring else { return }
                self.log.warning("MediaRemote helper terminated unexpectedly; scheduling restart")
                self.scheduleHelperRestart()
            }
        }

        do {
            try proc.run()
            helperHolder.set(proc)
            log.info("Started live MediaRemote JXA observer (pid=\(proc.processIdentifier))")
        } catch {
            log.error("Failed to start MediaRemote helper: \(error.localizedDescription)")
        }
    }

    private func scheduleHelperRestart() {
        restartTask?.cancel()
        restartTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard let self, !Task.isCancelled, self.isMonitoring else { return }
            self.launchMediaRemoteHelper()
        }
    }

    public static let browserBundlePrefixes: [String] = [
        "com.google.chrome",
        "org.chromium.",
        "com.apple.safari",
        "com.apple.webkit",
        "org.mozilla.firefox",
        "org.mozilla.nightly",
        "company.thebrowser.",
        "com.brave.browser",
        "com.microsoft.edgemac",
        "com.operasoftware.",
        "com.vivaldi.",
        "com.kagi.kagimacos",
        "app.zen-browser.",
        "com.duckduckgo.macos.browser",
        "org.torproject.torbrowser",
        "com.sigmaos."
    ]

    public static let browserAppNames: Set<String> = [
        "google chrome", "chrome", "chromium", "safari", "safari technology preview",
        "firefox", "firefox nightly", "arc", "dia", "brave", "brave browser",
        "microsoft edge", "edge", "opera", "opera gx", "vivaldi", "orion",
        "zen", "zen browser", "duckduckgo", "tor browser", "webkit"
    ]

    public static func isBrowserClient(
        bundleIdentifier: String,
        parentBundleIdentifier: String = "",
        appName: String = ""
    ) -> Bool {
        let bundles = [bundleIdentifier, parentBundleIdentifier]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }

        for bundle in bundles {
            if browserBundlePrefixes.contains(where: { bundle.hasPrefix($0) || bundle == $0 }) {
                return true
            }
        }

        let normalizedName = appName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !normalizedName.isEmpty && browserAppNames.contains(normalizedName) {
            return true
        }

        return false
    }

    private func applyHelperUpdate(_ update: MediaHelperUpdate) {
        receivedHelperSnapshot = true

        if update.active == false {
            isSystemNowPlayingBrowser = false
            hasActiveSystemMusicClient = false
            restoreLastMusicTrackAsPaused()
            return
        }

        let newApp = update.app ?? ""
        let newBundle = update.bundle ?? ""
        let newParentBundle = update.parentBundle ?? ""

        // Exclude web browsers cleanly without erasing our recently played music details
        if Self.isBrowserClient(
            bundleIdentifier: newBundle,
            parentBundleIdentifier: newParentBundle,
            appName: newApp
        ) {
            isSystemNowPlayingBrowser = true
            hasActiveSystemMusicClient = false
            restoreLastMusicTrackAsPaused()
            Task { [weak self] in
                await self?.refreshFromAppleScript(allowOverride: true)
            }
            return
        }

        // If the reported client PID has already exited (e.g. Music was closed),
        // don't treat it as an active live client.
        if let pid = update.pid, pid > 0, NSRunningApplication(processIdentifier: pid) == nil {
            hasActiveSystemMusicClient = false
            isSystemNowPlayingBrowser = false
            restoreLastMusicTrackAsPaused()
            return
        }

        isSystemNowPlayingBrowser = false
        hasActiveSystemMusicClient = true

        let newTitle = update.title ?? ""
        let newArtist = update.artist ?? ""
        let newAlbum = update.album ?? ""
        let newDuration = max(0.0, update.duration ?? 0.0)
        let rawElapsed = max(0.0, update.elapsed ?? 0.0)
        let rate = update.rate ?? 0.0
        let playing = (update.state == 1) || (update.state == nil && rate > 0.0)

        let snapDate: Date
        if let ts = update.ts, ts > 1_000_000_000 {
            snapDate = Date(timeIntervalSince1970: ts)
        } else {
            snapDate = Date()
        }

        self.title = newTitle
        self.artist = newArtist.isEmpty ? (newApp.isEmpty ? "Now Playing" : newApp) : newArtist
        self.album = newAlbum
        self.appName = newApp
        self.bundleIdentifier = newBundle
        self.parentBundleIdentifier = newParentBundle
        self.clientPID = update.pid ?? 0
        self.duration = newDuration
        self.playbackRate = rate
        self.snapshotElapsed = rawElapsed
        self.snapshotDate = snapDate
        self.isPlaying = playing

        // Compute current elapsed position immediately using timestamp
        if playing && newDuration > 0 {
            let effRate = rate > 0 ? rate : 1.0
            let computed = min(newDuration, max(0.0, rawElapsed + max(0.0, Date().timeIntervalSince(snapDate)) * effRate))
            self.elapsedTime = computed
            self.playbackProgress = min(1.0, max(0.0, computed / newDuration))
        } else {
            self.elapsedTime = rawElapsed
            self.playbackProgress = newDuration > 0 ? min(1.0, max(0.0, rawElapsed / newDuration)) : 0.0
        }

        var updatedArtData: Data? = nil
        if let b64 = update.artBase64 {
            if b64.isEmpty {
                self.albumArtwork = nil
                self.lastArtKey = ""
            } else if let data = Data(base64Encoded: b64), let img = NSImage(data: data) {
                self.albumArtwork = img
                self.lastArtKey = update.artKey ?? ""
                updatedArtData = data
            }
        }

        saveCachedRecentTrack(artworkData: updatedArtData)
    }

    private func clearTrack() {
        if !self.title.isEmpty || self.isPlaying || self.albumArtwork != nil {
            self.title = ""
            self.artist = ""
            self.album = ""
            self.appName = ""
            self.bundleIdentifier = ""
            self.parentBundleIdentifier = ""
            self.clientPID = 0
            self.albumArtwork = nil
            self.lastArtKey = ""
            self.isPlaying = false
            self.playbackProgress = 0.0
            self.duration = 0.0
            self.elapsedTime = 0.0
            self.playbackRate = 0.0
            self.snapshotElapsed = 0.0
        }
    }

    // MARK: - AppleScript Queries & Recent Library Fallback

    public func refreshNowPlaying() async {
        await refreshFromAppleScript(allowOverride: isSystemNowPlayingBrowser || !hasActiveSystemMusicClient)
    }

    private func refreshFromAppleScript(allowOverride: Bool) async {
        let isSpotifyRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").isEmpty
        let isMusicRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty

        guard isSpotifyRunning || isMusicRunning else { return }

        var scriptParts: [String] = []
        if isSpotifyRunning {
            scriptParts.append("""
            if application "Spotify" is running then
                tell application "Spotify"
                    if player state is playing or player state is paused then
                        set st to "paused"
                        if player state is playing then set st to "playing"
                        return "Spotify|||" & (name of current track) & "|||" & (artist of current track) & "|||" & (album of current track) & "|||" & (player position as string) & "|||" & ((duration of current track) / 1000 as string) & "|||" & st
                    end if
                end tell
            end if
            """)
        }
        if isMusicRunning {
            scriptParts.append("""
            if application "Music" is running then
                tell application "Music"
                    if player state is playing or player state is paused then
                        set st to "paused"
                        if player state is playing then set st to "playing"
                        return "Music|||" & (name of current track) & "|||" & (artist of current track) & "|||" & (album of current track) & "|||" & (player position as string) & "|||" & (duration of current track as string) & "|||" & st
                    end if
                end tell
            end if
            """)
        }
        scriptParts.append("return \"\"")
        let script = scriptParts.joined(separator: "\n")

        let rawOutput: String? = await Task.detached {
            var error: NSDictionary?
            guard let appleScript = NSAppleScript(source: script) else { return nil }
            return appleScript.executeAndReturnError(&error).stringValue
        }.value

        guard allowOverride || !receivedHelperSnapshot else { return }

        if let stringValue = rawOutput, !stringValue.isEmpty {
            let parts = stringValue.components(separatedBy: "|||")
            if parts.count >= 7 {
                let sourceApp = parts[0]
                let newTitle = parts[1]
                let newArtist = parts[2]
                let newAlbum = parts[3]
                let pos = Double(parts[4].replacingOccurrences(of: ",", with: ".")) ?? 0.0
                let dur = Double(parts[5].replacingOccurrences(of: ",", with: ".")) ?? 0.0
                let playing = parts[6] == "playing"
                let progress = dur > 0 ? min(1.0, max(0.0, pos / dur)) : 0.0

                self.appName = sourceApp
                self.bundleIdentifier = sourceApp == "Spotify" ? "com.spotify.client" : "com.apple.Music"
                self.parentBundleIdentifier = ""
                self.clientPID = 0
                self.title = newTitle
                self.artist = newArtist
                self.album = newAlbum
                self.duration = dur
                self.elapsedTime = pos
                self.snapshotElapsed = pos
                self.snapshotDate = Date()
                self.playbackProgress = progress
                self.isPlaying = playing
                self.playbackRate = playing ? 1.0 : 0.0

                let artData = await fetchCurrentArtworkFromAppleScript(sourceApp: sourceApp)
                if let artData, let img = NSImage(data: artData) {
                    self.albumArtwork = img
                }
                saveCachedRecentTrack(artworkData: artData)
            }
        }
    }

    private func fetchCurrentArtworkFromAppleScript(sourceApp: String) async -> Data? {
        guard sourceApp == "Music" else { return nil }
        return await Task.detached {
            let script = """
            tell application "Music"
                if (count of artworks of current track) > 0 then
                    return raw data of artwork 1 of current track
                end if
            end tell
            """
            var error: NSDictionary?
            guard let appleScript = NSAppleScript(source: script) else { return nil }
            let desc = appleScript.executeAndReturnError(&error)
            return desc.data.isEmpty ? nil : desc.data
        }.value
    }

    private func fetchMostRecentLibraryTrack() async {
        let isMusicRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty
        guard isMusicRunning else { return }

        let result: (title: String, artist: String, album: String, duration: Double, artData: Data?)? = await Task.detached {
            let metaScript = """
            tell application "Music"
                if (count of tracks of library playlist 1) is 0 then return ""
                set bestTrack to missing value
                set bestDate to missing value
                repeat with tr in (every track of library playlist 1)
                    try
                        set pd to played date of tr
                        if pd is not missing value then
                            if bestDate is missing value or pd > bestDate then
                                set bestDate to pd
                                set bestTrack to tr
                            end if
                        end if
                    end try
                end repeat
                if bestTrack is missing value then
                    set bestTrack to track 1 of library playlist 1
                end if
                return (name of bestTrack) & "|||" & (artist of bestTrack) & "|||" & (album of bestTrack) & "|||" & (duration of bestTrack as string)
            end tell
            """
            var error: NSDictionary?
            guard let s = NSAppleScript(source: metaScript),
                  let str = s.executeAndReturnError(&error).stringValue,
                  !str.isEmpty else {
                return nil
            }
            let parts = str.components(separatedBy: "|||")
            guard parts.count >= 4 else { return nil }
            let t = parts[0]
            let a = parts[1]
            let alb = parts[2]
            let dur = Double(parts[3].replacingOccurrences(of: ",", with: ".")) ?? 0.0

            let artScript = """
            tell application "Music"
                if (count of tracks of library playlist 1) is 0 then return missing value
                set bestTrack to missing value
                set bestDate to missing value
                repeat with tr in (every track of library playlist 1)
                    try
                        set pd to played date of tr
                        if pd is not missing value then
                            if bestDate is missing value or pd > bestDate then
                                set bestDate to pd
                                set bestTrack to tr
                            end if
                        end if
                    end try
                end repeat
                if bestTrack is missing value then set bestTrack to track 1 of library playlist 1
                if (count of artworks of bestTrack) > 0 then
                    return raw data of artwork 1 of bestTrack
                end if
            end tell
            """
            var artErr: NSDictionary?
            var artBytes: Data? = nil
            if let asArt = NSAppleScript(source: artScript) {
                let desc = asArt.executeAndReturnError(&artErr)
                if !desc.data.isEmpty {
                    artBytes = desc.data
                }
            }
            return (t, a, alb, dur, artBytes)
        }.value

        guard let result, self.title.isEmpty else { return }
        self.appName = "Music"
        self.bundleIdentifier = "com.apple.Music"
        self.parentBundleIdentifier = ""
        self.title = result.title
        self.artist = result.artist
        self.album = result.album
        self.duration = result.duration
        self.elapsedTime = 0
        self.snapshotElapsed = 0
        self.playbackProgress = 0
        self.isPlaying = false
        self.playbackRate = 0
        if let data = result.artData, let img = NSImage(data: data) {
            self.albumArtwork = img
        }
        saveCachedRecentTrack(artworkData: result.artData)
    }

    // MARK: - Open Source Player App

    public func openSourceApp() {
        let candidateBundleIDs = [bundleIdentifier, parentBundleIdentifier]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard !Self.isBrowserClient(
            bundleIdentifier: bundleIdentifier,
            parentBundleIdentifier: parentBundleIdentifier,
            appName: appName
        ) else {
            return
        }

        // 1. Try direct running app or Workspace launch by bundle identifier
        for bid in candidateBundleIDs {
            if openApp(bundleIdentifier: bid) {
                return
            }
        }

        // 2. Try activating by running client PID
        if clientPID > 0, let running = NSRunningApplication(processIdentifier: pid_t(clientPID)) {
            if let url = running.bundleURL {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
                return
            }
            running.activate(options: [.activateAllWindows])
            return
        }

        // 3. Fallback: match by display name across running applications
        let targetName = appName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !targetName.isEmpty {
            if let match = NSWorkspace.shared.runningApplications.first(where: {
                ($0.localizedName?.lowercased() == targetName) ||
                ($0.localizedName?.lowercased().contains(targetName) ?? false)
            }) {
                if let url = match.bundleURL {
                    NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
                    return
                }
                match.activate(options: [.activateAllWindows])
                return
            }
        }

        log.warning("Could not locate source app to open (app='\(appName)', bundle='\(bundleIdentifier)')")
    }

    @discardableResult
    private func openApp(bundleIdentifier bid: String) -> Bool {
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bid) {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: config)
            return true
        }
        if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bid).first {
            running.activate(options: [.activateAllWindows])
            return true
        }
        return false
    }

    // MARK: - Playback Controls

    private func isTargetMusicAppRunning(bundleID: String) -> Bool {
        let running = !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
        if !running { return false }
        if clientPID > 0 && bundleIdentifier == bundleID {
            return NSRunningApplication(processIdentifier: clientPID) != nil
        }
        return true
    }

    public func togglePlayPause() {
        let targetBundle = preferredMusicBundleID()
        let isTargetRunning = isTargetMusicAppRunning(bundleID: targetBundle)

        // 1. Only send MediaRemote command if the music app is ACTUALLY running AND owns localDestination
        if isTargetRunning && !isSystemNowPlayingBrowser && hasActiveSystemMusicClient && !title.isEmpty {
            let command: Int32 = isPlaying ? 1 /* Pause */ : 0 /* Play */
            if let sendCmd = mrSendCommand {
                let sent = sendCmd(command, nil)
                if !sent {
                    _ = sendCmd(2 /* TogglePlayPause */, nil)
                }
                return
            }
        }

        // 2. Otherwise (app is closed, stopped, or browser holds localDestination):
        // launch/control the music app directly without touching browsers.
        if isPlaying {
            pauseMusicAppDirectly()
        } else {
            playRecentlyPlayedMusic()
        }
    }

    private func pauseMusicAppDirectly() {
        let targetBundle = preferredMusicBundleID()
        let script: String
        if targetBundle == "com.spotify.client" {
            script = """
            if application "Spotify" is running then tell application "Spotify" to pause
            """
        } else {
            script = """
            if application "Music" is running then tell application "Music" to pause
            """
        }
        runScript(script)
    }

    private func playRecentlyPlayedMusic() {
        let targetBundle = preferredMusicBundleID()
        let preferredTitle = self.title.isEmpty ? (lastCachedTrack?.title ?? "") : self.title
        let escapedTitle = preferredTitle
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")

        let script: String
        if targetBundle == "com.spotify.client" {
            script = """
            tell application "Spotify"
                play
            end tell
            """
        } else {
            // Apple Music:
            // - If already paused with a current track -> play
            // - If stopped (e.g. cold launch from closed state) -> find wantedTitle in library/playlists
            //   or play the track with the most recent played date
            script = """
            tell application "Music"
                repeat 15 times
                    try
                        if (count of tracks of library playlist 1) > 0 then exit repeat
                    end try
                    delay 0.2
                end repeat
                if player state is paused then
                    play
                else if player state is playing then
                    -- already playing
                else
                    set targetTrack to missing value
                    set wantedTitle to "\(escapedTitle)"
                    if wantedTitle is not "" then
                        try
                            set foundTracks to (every track of library playlist 1 whose name is wantedTitle)
                            if (count of foundTracks) > 0 then set targetTrack to item 1 of foundTracks
                        end try
                        if targetTrack is missing value then
                            try
                                repeat with aPlaylist in (every user playlist)
                                    set foundTracks to (every track of aPlaylist whose name is wantedTitle)
                                    if (count of foundTracks) > 0 then
                                        set targetTrack to item 1 of foundTracks
                                        exit repeat
                                    end if
                                end repeat
                            end try
                        end if
                    end if
                    if targetTrack is missing value then
                        set bestDate to missing value
                        repeat with aTrack in (every track of library playlist 1)
                            try
                                set playedAt to played date of aTrack
                                if playedAt is not missing value then
                                    if bestDate is missing value or playedAt > bestDate then
                                        set bestDate to playedAt
                                        set targetTrack to aTrack
                                    end if
                                end if
                            end try
                        end repeat
                    end if
                    if targetTrack is missing value and (count of tracks of library playlist 1) > 0 then
                        set targetTrack to track 1 of library playlist 1
                    end if
                    if targetTrack is not missing value then
                        play targetTrack
                    else
                        play
                    end if
                end if
            end tell
            """
        }

        Task { [weak self] in
            guard let self else { return }

            // If Music/Spotify is currently closed, launch it cleanly in background first and wait for it to be ready
            let wasClosed = NSRunningApplication.runningApplications(withBundleIdentifier: targetBundle).isEmpty
            if wasClosed, let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: targetBundle) {
                let config = NSWorkspace.OpenConfiguration()
                config.activates = false
                config.hides = true
                _ = try? await NSWorkspace.shared.openApplication(at: appURL, configuration: config)
                try? await Task.sleep(for: .milliseconds(850))
            }

            let errMsg = await self.executeAppleScriptWithFallback(script)
            if let errMsg {
                self.log.error("Failed to start recently played music (\(targetBundle)): \(errMsg)")
            }

            try? await Task.sleep(for: .milliseconds(450))
            await self.refreshFromAppleScript(allowOverride: true)
        }
    }

    private func executeAppleScriptWithFallback(_ script: String) async -> String? {
        await Task.detached {
            var error: NSDictionary?
            if let appleScript = NSAppleScript(source: script) {
                _ = appleScript.executeAndReturnError(&error)
                if error == nil {
                    return nil
                }
            }
            // Fallback via /usr/bin/osascript if in-process NSAppleScript returned an error
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            proc.arguments = ["-e", script]
            let errPipe = Pipe()
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = errPipe
            do {
                try proc.run()
                proc.waitUntilExit()
                if proc.terminationStatus == 0 {
                    return nil
                }
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                return String(data: errData, encoding: .utf8) ?? "osascript exit \(proc.terminationStatus)"
            } catch {
                return error.localizedDescription
            }
        }.value
    }

    private func preferredMusicBundleID() -> String {
        if !bundleIdentifier.isEmpty && !Self.isBrowserClient(bundleIdentifier: bundleIdentifier) {
            return bundleIdentifier
        }
        if let cached = lastCachedTrack, !cached.bundleIdentifier.isEmpty {
            return cached.bundleIdentifier
        }
        if !NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").isEmpty {
            return "com.spotify.client"
        }
        if !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty {
            return "com.apple.Music"
        }
        if NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.spotify.client") != nil {
            return "com.spotify.client"
        }
        return "com.apple.Music"
    }

    public func nextTrack() {
        let bid = preferredMusicBundleID()
        let isRunning = isTargetMusicAppRunning(bundleID: bid)
        if isRunning && !isSystemNowPlayingBrowser && hasActiveSystemMusicClient, let sendCmd = mrSendCommand {
            _ = sendCmd(4 /* NextTrack */, nil)
        } else if !isRunning {
            playRecentlyPlayedMusic()
        } else {
            let script = bid == "com.spotify.client"
                ? "if application \"Spotify\" is running then tell application \"Spotify\" to next track"
                : "if application \"Music\" is running then tell application \"Music\" to next track"
            runScript(script)
        }
    }

    public func previousTrack() {
        let bid = preferredMusicBundleID()
        let isRunning = isTargetMusicAppRunning(bundleID: bid)
        if isRunning && !isSystemNowPlayingBrowser && hasActiveSystemMusicClient, let sendCmd = mrSendCommand {
            _ = sendCmd(5 /* PreviousTrack */, nil)
        } else if !isRunning {
            playRecentlyPlayedMusic()
        } else {
            let script = bid == "com.spotify.client"
                ? "if application \"Spotify\" is running then tell application \"Spotify\" to previous track"
                : "if application \"Music\" is running then tell application \"Music\" to previous track"
            runScript(script)
        }
    }

    public func seek(to progress: Double) {
        let clamped = min(1.0, max(0.0, progress))
        let targetSec = clamped * duration
        self.playbackProgress = clamped
        self.elapsedTime = targetSec
        self.snapshotElapsed = targetSec
        self.snapshotDate = Date()

        let bid = preferredMusicBundleID()
        if isTargetMusicAppRunning(bundleID: bid) && !isSystemNowPlayingBrowser && hasActiveSystemMusicClient,
           let setElapsed = mrSetElapsedTime {
            setElapsed(targetSec)
        } else {
            let script = bid == "com.spotify.client"
                ? "if application \"Spotify\" is running then tell application \"Spotify\" to set player position to \(targetSec)"
                : "if application \"Music\" is running then tell application \"Music\" to set player position to \(targetSec)"
            runScript(script)
        }
    }

    private func runScript(_ source: String) {
        Task.detached {
            var error: NSDictionary?
            if let appleScript = NSAppleScript(source: source) {
                appleScript.executeAndReturnError(&error)
            }
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds > 0 && !seconds.isNaN && !seconds.isInfinite else { return "0:00" }
        let total = Int(seconds)
        let s = total % 60
        let m = (total / 60) % 60
        let h = total / 3600
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        } else {
            return String(format: "%d:%02d", m, s)
        }
    }
}

private final class HelperProcessHolder: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?

    func set(_ proc: Process) {
        lock.lock()
        process = proc
        lock.unlock()
    }

    func terminate() {
        lock.lock()
        let proc = process
        process = nil
        lock.unlock()
        guard let proc else { return }
        if let outPipe = proc.standardOutput as? Pipe {
            outPipe.fileHandleForReading.readabilityHandler = nil
        }
        if proc.isRunning {
            proc.terminate()
        }
    }
}

private final class LineStreamBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var buffer = Data()

    func appendAndExtractLines(_ chunk: Data) -> [Data] {
        lock.lock()
        defer { lock.unlock() }
        buffer.append(chunk)
        var lines: [Data] = []
        while let newlineIndex = buffer.firstIndex(of: 0x0A) {
            let line = buffer.subdata(in: buffer.startIndex..<newlineIndex)
            buffer.removeSubrange(buffer.startIndex...newlineIndex)
            if !line.isEmpty {
                lines.append(line)
            }
        }
        return lines
    }
}
