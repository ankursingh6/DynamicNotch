import MediaPlayer
import AppKit
import Diagnostics

@MainActor
@Observable
public final class MediaSessionMonitor {
    public var title: String = ""
    public var artist: String = ""
    public var albumArtwork: NSImage? = nil
    public var isPlaying: Bool = false
    public var playbackProgress: Double = 0.0  // 0.0 ... 1.0
    public var duration: TimeInterval = 0.0

    private var monitorTask: Task<Void, Never>? = nil
    private let log = AppLogger(category: "MediaFeature")

    public init() {}

    public func startMonitoring() {
        monitorTask?.cancel()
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

    private func refreshNowPlaying() async {
        let info = MPNowPlayingInfoCenter.default().nowPlayingInfo
        let newTitle = info?[MPMediaItemPropertyTitle] as? String ?? ""
        let newArtist = info?[MPMediaItemPropertyArtist] as? String ?? ""
        let newDuration = info?[MPMediaItemPropertyPlaybackDuration] as? TimeInterval ?? 0.0
        let elapsed = info?[MPNowPlayingInfoPropertyElapsedPlaybackTime] as? TimeInterval ?? 0.0
        let rate = info?[MPNowPlayingInfoPropertyPlaybackRate] as? Double ?? 0.0

        if !newTitle.isEmpty {
            self.title = newTitle
            self.artist = newArtist
            self.duration = newDuration
            self.playbackProgress = newDuration > 0 ? min(1.0, max(0.0, elapsed / newDuration)) : 0.0
            self.isPlaying = rate > 0.0

            if let artwork = info?[MPMediaItemPropertyArtwork] as? MPMediaItemArtwork {
                self.albumArtwork = artwork.image(at: CGSize(width: 80, height: 80))
            } else {
                self.albumArtwork = nil
            }
        } else {
            // Check if Music or Spotify is actually running before invoking AppleScript
            let isMusicRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty
            let isSpotifyRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").isEmpty

            guard isMusicRunning || isSpotifyRunning else {
                if !self.title.isEmpty {
                    self.title = ""
                    self.artist = ""
                    self.isPlaying = false
                    self.playbackProgress = 0.0
                }
                return
            }

            // Check via AppleScript for Spotify or Apple Music when NowPlayingInfo is unpopulated
            Task.detached(priority: .background) { [weak self] in
                guard let self else { return }
                var error: NSDictionary?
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

                            await MainActor.run {
                                self.title = title
                                self.artist = artist
                                self.duration = dur
                                self.playbackProgress = progress
                                self.isPlaying = isPlaying
                            }
                        }
                    }
                }
            }
        }
    }

    public func togglePlayPause() {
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

    public func nextTrack() {
        let script = """
        if application "Music" is running then
            tell application "Music" to next track
        else if application "Spotify" is running then
            tell application "Spotify" to next track
        end if
        """
        runScript(script)
    }

    public func previousTrack() {
        let script = """
        if application "Music" is running then
            tell application "Music" to previous track
        else if application "Spotify" is running then
            tell application "Spotify" to previous track
        end if
        """
        runScript(script)
    }

    public func seek(to progress: Double) {
        let targetSec = progress * duration
        let script = """
        if application "Music" is running then
            tell application "Music" to set player position to \(targetSec)
        else if application "Spotify" is running then
            tell application "Spotify" to set player position to \(targetSec)
        end if
        """
        runScript(script)
        self.playbackProgress = progress
    }

    private func runScript(_ source: String) {
        Task.detached {
            var error: NSDictionary?
            if let appleScript = NSAppleScript(source: source) {
                appleScript.executeAndReturnError(&error)
            }
        }
    }
}
