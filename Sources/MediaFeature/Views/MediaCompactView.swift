import SwiftUI
import DesignSystem

public struct MediaCompactView: View {
    @Bindable var monitor: MediaSessionMonitor

    public init(monitor: MediaSessionMonitor) {
        self.monitor = monitor
    }

    public var body: some View {
        HStack(spacing: 6) {
            if let image = monitor.albumArtwork {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 16, height: 16)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.notchAccent)
            }

            Text(monitor.title.isEmpty ? "Playing" : monitor.title)
                .font(.notchCaption)
                .foregroundStyle(.white)
                .lineLimit(1)
                .frame(maxWidth: 120, alignment: .leading)

            if monitor.isPlaying {
                EqualizerBars()
            }
        }
    }
}

private struct EqualizerBars: View {
    @State private var bar1Height: CGFloat = 4
    @State private var bar2Height: CGFloat = 8
    @State private var bar3Height: CGFloat = 6

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.notchAccent)
                .frame(width: 2, height: bar1Height)
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.notchAccent)
                .frame(width: 2, height: bar2Height)
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.notchAccent)
                .frame(width: 2, height: bar3Height)
        }
        .frame(height: 10)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.35).repeatForever(autoreverses: true)) {
                bar1Height = 9
            }
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) {
                bar2Height = 3
            }
            withAnimation(.easeInOut(duration: 0.4).repeatForever(autoreverses: true)) {
                bar3Height = 10
            }
        }
    }
}
