import SwiftUI
import FeatureRegistry
import TimerFeature
import MediaFeature
import DesignSystem

// MARK: – Collapsed pill

/// Shown when the notch is resting. Displays the active compact activity
/// (timer left ear, media) or the subtle sleek bottom handle.
struct NotchCollapsedView: View {
    @ObservedObject var registry: FeatureRegistry
    let notchWidth: CGFloat
    let timerEngine: TimerEngine = .shared
    let mediaMonitor: MediaSessionMonitor = .shared

    var body: some View {
        if timerEngine.isLiveActive {
            // Live Activity Timer: Placed strictly to the LEFT of the physical notch,
            // with a safety gap matching the physical camera, and progress ring / alarm on the right.
            HStack(spacing: 0) {
                // ── Left Wing: Directly to the left of the MacBook camera notch ───
                HStack(spacing: 5) {
                    if timerEngine.engineState == .finished {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color.red)

                        Text("00:00")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.red)
                    } else {
                        Image(systemName: "timer")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(timerEngine.engineState == .running ? Color.orange : Color.notchSecondary)

                        Text(timerEngine.formattedTime)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 78, alignment: .leading)
                .padding(.leading, 12)

                // ── Center Notch Safety Gap (Matches physical camera cutout) ───
                Spacer(minLength: 0)
                    .frame(width: notchWidth)

                // ── Right Wing: Countdown progress ring or alarm indicator ───
                HStack {
                    if timerEngine.engineState == .finished {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.red)
                    } else {
                        ZStack {
                            Circle()
                                .stroke(Color.white.opacity(0.18), lineWidth: 2)
                            Circle()
                                .trim(from: 0, to: timerEngine.progress)
                                .stroke(Color.orange, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }
                        .frame(width: 13, height: 13)
                    }
                }
                .frame(width: 78, alignment: .trailing)
                .padding(.trailing, 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture {
                if timerEngine.engineState == .finished {
                    timerEngine.cancel()
                }
            }
        } else if mediaMonitor.isPlaying {
            // ── Music Live Activity: Left of physical notch ──────────────────
            HStack(spacing: 0) {
                // Left Wing: Equalizer animation + song title
                HStack(spacing: 5) {
                    CollapsedEqualizerBars()
                    Text(mediaMonitor.title.isEmpty ? "Playing" : mediaMonitor.title)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(width: 78, alignment: .leading)
                .padding(.leading, 12)

                // Center Notch Safety Gap
                Spacer(minLength: 0)
                    .frame(width: notchWidth)

                // Right Wing: Mini album banner + circular playback progress arc
                HStack(spacing: 5) {
                    if let art = mediaMonitor.albumArtwork {
                        Image(nsImage: art)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 15, height: 15)
                            .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
                    }
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.18), lineWidth: 2)
                        Circle()
                            .trim(from: 0, to: mediaMonitor.playbackProgress)
                            .stroke(Color.notchAccent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    .frame(width: 13, height: 13)
                }
                .frame(width: 78, alignment: .trailing)
                .padding(.trailing, 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let activeID = registry.activeFeatureID,
                  let view = registry.compactView(for: activeID) {
            view
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            // Idle notch indicator: sleek subtle glowing accent line at the bottom rim of the notch
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.clear, Color.white.opacity(0.35), Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: 44, height: 2.5)
                    .padding(.bottom, 2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: – Collapsed mini equalizer bars (3-bar animated audio indicator)

private struct CollapsedEqualizerBars: View {
    @State private var h1: CGFloat = 3
    @State private var h2: CGFloat = 8
    @State private var h3: CGFloat = 5

    var body: some View {
        HStack(alignment: .bottom, spacing: 1.5) {
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.notchAccent)
                .frame(width: 2, height: h1)
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.notchAccent)
                .frame(width: 2, height: h2)
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.notchAccent)
                .frame(width: 2, height: h3)
        }
        .frame(height: 10)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.38).repeatForever(autoreverses: true)) { h1 = 10 }
            withAnimation(.easeInOut(duration: 0.52).repeatForever(autoreverses: true)) { h2 = 3 }
            withAnimation(.easeInOut(duration: 0.44).repeatForever(autoreverses: true)) { h3 = 9 }
        }
    }
}

// MARK: – Compact activity pill

/// A slightly larger pill showing a quick-glance live activity.
struct NotchCompactActivityView: View {
    @ObservedObject var registry: FeatureRegistry

    var body: some View {
        HStack(spacing: 8) {
            if let id = registry.activeFeatureID,
               let view = registry.compactView(for: id) {
                view
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
