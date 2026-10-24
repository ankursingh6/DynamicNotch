import SwiftUI
import DesignSystem

public struct MediaExpandedView: View {
    @Bindable var monitor: MediaSessionMonitor

    @State private var isHoveringPrev = false
    @State private var isHoveringPlay = false
    @State private var isHoveringNext = false

    public init(monitor: MediaSessionMonitor) {
        self.monitor = monitor
    }

    public var body: some View {
        HStack(spacing: 16) {
            // Album art / Video thumbnail or fallback
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.notchSurface)

                if let image = monitor.albumArtwork {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 88, height: 88)
                        .clipped()
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: 30))
                        .foregroundStyle(Color.notchSecondary)
                }
            }
            .frame(width: 88, height: 88)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.35), radius: 6, y: 3)

            VStack(alignment: .leading, spacing: 6) {
                // Title
                Text(monitor.title.isEmpty ? "No Media Playing" : monitor.title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                // Artist / Channel
                Text(monitor.artist.isEmpty ? "Play media in Chrome, YouTube, Spotify, or Music" : monitor.artist)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.65))
                    .lineLimit(1)

                // Progress Bar (Scrubber)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.15))
                            .frame(height: 5)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color.notchAccent, Color.cyan],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(0, min(geo.size.width, geo.size.width * monitor.playbackProgress)), height: 5)
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let progress = max(0.0, min(1.0, value.location.x / geo.size.width))
                                monitor.seek(to: progress)
                            }
                    )
                }
                .frame(height: 6)
                .padding(.top, 2)

                // Length & Time display (Elapsed / Total duration)
                HStack {
                    Text(monitor.formattedElapsedTime)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.65))

                    Spacer()

                    Text(monitor.formattedDuration)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.65))
                }

                // Playback Controls
                HStack(spacing: 20) {
                    Button(action: { monitor.previousTrack() }) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(isHoveringPrev ? .white : Color.white.opacity(0.7))
                            .scaleEffect(isHoveringPrev ? 1.15 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .onHover { isHoveringPrev = $0 }
                    .help("Previous Track")

                    Button(action: { monitor.togglePlayPause() }) {
                        ZStack {
                            Circle()
                                .fill(Color.notchAccent)
                                .frame(width: 32, height: 32)
                            Image(systemName: monitor.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        .scaleEffect(isHoveringPlay ? 1.1 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .onHover { isHoveringPlay = $0 }
                    .help(monitor.isPlaying ? "Pause" : "Play")

                    Button(action: { monitor.nextTrack() }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(isHoveringNext ? .white : Color.white.opacity(0.7))
                            .scaleEffect(isHoveringNext ? 1.15 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .onHover { isHoveringNext = $0 }
                    .help("Next Track")
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
    }
}
