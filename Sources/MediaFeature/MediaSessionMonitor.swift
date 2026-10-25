import AppKit
import Foundation
import Diagnostics

public struct NowPlayingSnapshot: Sendable {
    public let title: String
    public let artist: String
    public let duration: Double
    public let elapsedTime: Double
    public let rate: Double
    public let artData: Data?

    public init(
        title: String = "",
        artist: String = "",
        duration: Double = 0.0,
        elapsedTime: Double = 0.0,
        rate: Double = 0.0,
        artData: Data? = nil
    ) {
        self.title = title
        self.artist = artist
        self.duration = duration
        self.elapsedTime = elapsedTime
        self.rate = rate
        self.artData = artData
    }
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

    public var formattedElapsedTime: String {
        formatTime(elapsedTime)
    }

    public var formattedDuration: String {
        formatTime(duration)
    }

    private var monitorTask: Task<Void, Never>? = nil
    private let log = AppLogger(category: "MediaFeature")

    // Dynamic MediaRemote bindings
    private typealias MRMediaRemoteGetNowPlayingInfoFunction = @convention(c) (DispatchQueue, @escaping ([String: Any]) -> Void) -> Void
    private typealias MRMediaRemoteSendCommandFunction = @convention(c) (Int32, AnyObject?) -> Bool

    private var mrGetNowPlayingInfo: MRMediaRemoteGetNowPlayingInfoFunction?
    private var mrSendCommand: MRMediaRemoteSendCommandFunction?

    public init() {
        loadMediaRemoteSymbols()
    }

    private func loadMediaRemoteSymbols() {
        if let handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW) {
            if let getSym = dlsym(handle, "MRMediaRemoteGetNowPlayingInfo") {
                mrGetNowPlayingInfo = unsafeBitCast(getSym, to: MRMediaRemoteGetNowPlayingInfoFunction.self)
            }
            if let cmdSym = dlsym(handle, "MRMediaRemoteSendCommand") {
                mrSendCommand = unsafeBitCast(cmdSym, to: MRMediaRemoteSendCommandFunction.self)
            }
            log.info("MediaRemote framework loaded successfully")
        } else {
            log.warning("MediaRemote framework could not be loaded directly")
        }
    }

    public func startMonitoring() {
        guard monitorTask == nil else { return }
        monitorTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshNowPlaying()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        log.info("MediaSessionMonitor started")
    }

    public func stopMonitoring() {
        monitorTask?.cancel()
        monitorTask = nil
        log.info("MediaSessionMonitor stopped")
    }

    public func refreshNowPlaying() async {
        // 1. Try MediaRemote (system-wide: Chrome, Safari, Spotify, Music, YouTube, Podcasts, VLC, etc.)
        if let getInfo = mrGetNowPlayingInfo {
            let snapshot: NowPlayingSnapshot? = await withCheckedContinuation { continuation in
                getInfo(DispatchQueue.global(qos: .userInitiated)) { dict in
                    let snap = NowPlayingSnapshot(
                        title: dict["kMRMediaRemoteNowPlayingInfoTitle"] as? String ?? "",
                        artist: dict["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? "",
                        duration: dict["kMRMediaRemoteNowPlayingInfoDuration"] as? Double ?? 0.0,
                        elapsedTime: dict["kMRMediaRemoteNowPlayingInfoElapsedTime"] as? Double ?? 0.0,
                        rate: dict["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? Double ?? 0.0,
                        artData: dict["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data
                    )
                    continuation.resume(returning: snap)
                }
            }

            if let snapshot, !snapshot.title.isEmpty {
                self.title = snapshot.title
                self.artist = snapshot.artist.isEmpty ? "Now Playing" : snapshot.artist
                self.duration = snapshot.duration
                self.elapsedTime = snapshot.elapsedTime
                self.playbackProgress = snapshot.duration > 0 ? min(1.0, max(0.0, snapshot.elapsedTime / snapshot.duration)) : 0.0
                self.isPlaying = snapshot.rate > 0.0

                if let artData = snapshot.artData {
                    self.albumArtwork = NSImage(data: artData)
                }

                return
            }
        }

        // 2. Fallback: Apple Music & Spotify via AppleScript
        await refreshFromAppleScript()
    }

    private func refreshFromAppleScript() async {
        let isMusicRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty
        let isSpotifyRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").isEmpty

        guard isMusicRunning || isSpotifyRunning else {
            // Neither media player is running and MediaRemote didn't find active audio
            if !self.title.isEmpty {
                self.title = ""
                self.artist = ""
                self.albumArtwork = nil
                self.isPlaying = false
                self.playbackProgress = 0.0
                self.duration = 0.0
                self.elapsedTime = 0.0
            }
            return
        }

        let script = """
        if application "Music" is running then
            tell application "Music"
                if player state is playing then
                    return (name of current track) & "|||" & (artist of current track) & "|||" & (player position as string) & "|||" & (duration of current track as string) & "|||playing"
                else if player state is paused then
                    return (name of current track) & "|||" & (artist of current track) & "|||" & (player position as string) & "|||" & (duration of current track as string) & "|||paused"
                end if
            end tell
        else if application "Spotify" is running then
            tell application "Spotify"
                if player state is playing then
                    return (name of current track) & "|||" & (artist of current track) & "|||" & (player position as string) & "|||" & ((duration of current track) / 1000 as string) & "|||playing"
                else if player state is paused then
                    return (name of current track) & "|||" & (artist of current track) & "|||" & (player position as string) & "|||" & ((duration of current track) / 1000 as string) & "|||paused"
                end if
            end tell
        end if
        return ""
        """

        var error: NSDictionary?
        if let appleScript = NSAppleScript(source: script) {
            let result = appleScript.executeAndReturnError(&error)
            if let stringValue = result.stringValue, !stringValue.isEmpty {
                let parts = stringValue.components(separatedBy: "|||")
                if parts.count >= 5 {
                    let title = parts[0]
                    let artist = parts[1]
                    let pos = Double(parts[2]) ?? 0.0
                    let dur = Double(parts[3]) ?? 0.0
                    let isPlaying = parts[4] == "playing"
                    let progress = dur > 0 ? min(1.0, max(0.0, pos / dur)) : 0.0

                    self.title = title
                    self.artist = artist
                    self.duration = dur
                    self.elapsedTime = pos
                    self.playbackProgress = progress
                    self.isPlaying = isPlaying
                }
            }
        }
    }

    public func togglePlayPause() {
        if let sendCmd = mrSendCommand {
            _ = sendCmd(2 /* TogglePlayPause */, nil)
            self.isPlaying.toggle()
        } else {
            let script = """
            if application "Music" is running then
                tell application "Music" to playpause
            else if application "Spotify" is running then
                tell application "Spotify" to playpause
            end if
            """
            runScript(script)
            self.isPlaying.toggle()
        }
    }

    public func nextTrack() {
        if let sendCmd = mrSendCommand {
            _ = sendCmd(4 /* NextTrack */, nil)
        } else {
            let script = """
            if application "Music" is running then
                tell application "Music" to next track
            else if application "Spotify" is running then
                tell application "Spotify" to next track
            end if
            """
            runScript(script)
        }
    }

    public func previousTrack() {
        if let sendCmd = mrSendCommand {
            _ = sendCmd(5 /* PreviousTrack */, nil)
        } else {
            let script = """
            if application "Music" is running then
                tell application "Music" to previous track
            else if application "Spotify" is running then
                tell application "Spotify" to previous track
            end if
            """
            runScript(script)
        }
    }

    public func seek(to progress: Double) {
        let targetSec = progress * duration
        self.playbackProgress = progress
        self.elapsedTime = targetSec

        let script = """
        if application "Music" is running then
            tell application "Music" to set player position to \(targetSec)
        else if application "Spotify" is running then
            tell application "Spotify" to set player position to \(targetSec)
        end if
        """
        runScript(script)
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
