import SwiftUI
import DesignSystem

public struct MediaExpandedView: View {
    @Bindable var monitor: MediaSessionMonitor

    @State private var isHoveringPrev = false
    @State private var isHoveringPlay = false
    @State private var isHoveringNext = false
    @State private var isHoveringSource = false

    public init(monitor: MediaSessionMonitor) {
        self.monitor = monitor
    }

    private var canOpenSourceApp: Bool {
        !monitor.title.isEmpty && (!monitor.bundleIdentifier.isEmpty || !monitor.parentBundleIdentifier.isEmpty || !monitor.appName.isEmpty || monitor.clientPID > 0)
    }

    private var appBadgeSymbol: String {
        let lower = monitor.appName.lowercased()
        if lower.contains("chrome") || lower.contains("safari") || lower.contains("arc") || lower.contains("firefox") {
            return "globe"
        }
        if lower.contains("spotify") {
            return "waveform"
        }
        return "music.note"
    }

    private var subtitleText: String {
        if monitor.artist.isEmpty && monitor.album.isEmpty {
            return "Play media in Chrome, YouTube, Spotify, or Music"
        }
        if !monitor.artist.isEmpty && !monitor.album.isEmpty && monitor.album != monitor.artist {
            return "\(monitor.artist) — \(monitor.album)"
        }
        return monitor.artist.isEmpty ? monitor.album : monitor.artist
    }

    public var body: some View {
        HStack(spacing: 12) {
            // Album art / Music banner or fallback (clickable to open source app)
            Button {
                if canOpenSourceApp {
                    monitor.openSourceApp()
                }
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.notchSurface)

                        if let image = monitor.albumArtwork {
                            Image(nsImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 62, height: 62)
                                .clipped()
                        } else {
                            Image(systemName: "music.note")
                                .font(.system(size: 24))
                                .foregroundStyle(Color.notchSecondary)
                        }
                    }
                    .frame(width: 62, height: 62)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.white.opacity(isHoveringSource ? 0.35 : 0.12), lineWidth: 0.8)
                    )
                    .shadow(color: .black.opacity(0.35), radius: 4, y: 2)

                    if !monitor.appName.isEmpty {
                        Image(systemName: appBadgeSymbol)
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(4)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 0.5))
                            .offset(x: 3, y: 3)
                    }
                }
                .scaleEffect(isHoveringSource && canOpenSourceApp ? 1.03 : 1.0)
            }
            .buttonStyle(.plain)
            .help(canOpenSourceApp ? "Open \(monitor.appName.isEmpty ? "media app" : monitor.appName)" : "")
            .onHover { hovering in
                isHoveringSource = hovering
            }

            VStack(alignment: .leading, spacing: 3) {
                // Title & live app indicator (clickable to open source app)
                Button {
                    if canOpenSourceApp {
                        monitor.openSourceApp()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(monitor.title.isEmpty ? "No Media Playing" : monitor.title)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .underline(isHoveringSource && canOpenSourceApp, color: .white.opacity(0.4))
                            .lineLimit(1)

                        if !monitor.appName.isEmpty && !monitor.title.isEmpty {
                            Text(monitor.appName)
                                .font(.system(size: 8, weight: .semibold))
                                .foregroundStyle(Color.white.opacity(0.85))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Color.white.opacity(isHoveringSource ? 0.22 : 0.12), in: Capsule())
                        }
                    }
                }
                .buttonStyle(.plain)
                .help(canOpenSourceApp ? "Open \(monitor.appName.isEmpty ? "media app" : monitor.appName)" : "")
                .onHover { hovering in
                    isHoveringSource = hovering
                    if canOpenSourceApp {
                        if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                    }
                }

                // Artist — Album
                Text(subtitleText)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.6))
                    .lineLimit(1)

                // Progress Bar (Scrubber)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.15))
                            .frame(height: 3)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color.notchAccent, Color.cyan],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(0, min(geo.size.width, geo.size.width * monitor.playbackProgress)), height: 3)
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
                .frame(height: 5)
                .padding(.top, 1)

                // Time display & controls row
                HStack {
                    Text("\(monitor.formattedElapsedTime) / \(monitor.formattedDuration)")
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.6))

                    Spacer()

                    // Controls
                    HStack(spacing: 12) {
                        Button(action: { monitor.previousTrack() }) {
                            Image(systemName: "backward.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(isHoveringPrev ? .white : Color.white.opacity(0.7))
                        }
                        .buttonStyle(.plain)
                        .onHover { isHoveringPrev = $0 }

                        Button(action: { monitor.togglePlayPause() }) {
                            ZStack {
                                Circle()
                                    .fill(Color.notchAccent)
                                    .frame(width: 22, height: 22)
                                Image(systemName: monitor.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                            .scaleEffect(isHoveringPlay ? 1.1 : 1.0)
                        }
                        .buttonStyle(.plain)
                        .onHover { isHoveringPlay = $0 }

                        Button(action: { monitor.nextTrack() }) {
                            Image(systemName: "forward.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(isHoveringNext ? .white : Color.white.opacity(0.7))
                        }
                        .buttonStyle(.plain)
                        .onHover { isHoveringNext = $0 }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
