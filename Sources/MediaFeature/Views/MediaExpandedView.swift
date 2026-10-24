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
        HStack(spacing: Spacing.md) {
            // Album art or fallback
            ZStack {
                RoundedRectangle(cornerRadius: CornerRadius.button, style: .continuous)
                    .fill(Color.notchSurface)
                    .frame(width: 72, height: 72)

                if let image = monitor.albumArtwork {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: CornerRadius.button, style: .continuous))
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: IconSize.medium))
                        .foregroundStyle(Color.notchSecondary)
                }
            }

            VStack(alignment: .leading, spacing: Spacing.xs) {
                // Title & Artist
                Text(monitor.title.isEmpty ? "No Media Playing" : monitor.title)
                    .font(.notchTitle)
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(monitor.artist.isEmpty ? "Apple Music / Spotify" : monitor.artist)
                    .font(.notchSubtitle)
                    .foregroundStyle(Color.notchSecondary)
                    .lineLimit(1)

                // Progress Bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.notchSurface)
                            .frame(height: 4)

                        Capsule()
                            .fill(Color.notchAccent)
                            .frame(width: max(0, min(geo.size.width, geo.size.width * monitor.playbackProgress)), height: 4)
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
                .frame(height: 8)

                // Controls
                HStack(spacing: Spacing.lg) {
                    Button(action: { monitor.previousTrack() }) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(isHoveringPrev ? .white : Color.notchSecondary)
                            .scaleEffect(isHoveringPrev ? 1.15 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .onHover { isHoveringPrev = $0 }

                    Button(action: { monitor.togglePlayPause() }) {
                        Image(systemName: monitor.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(isHoveringPlay ? .white : Color.notchAccent)
                            .scaleEffect(isHoveringPlay ? 1.15 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .onHover { isHoveringPlay = $0 }

                    Button(action: { monitor.nextTrack() }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(isHoveringNext ? .white : Color.notchSecondary)
                            .scaleEffect(isHoveringNext ? 1.15 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .onHover { isHoveringNext = $0 }
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
