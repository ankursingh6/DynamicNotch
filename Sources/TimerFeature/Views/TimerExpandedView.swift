import SwiftUI
import DesignSystem

public struct TimerExpandedView: View {
    @Bindable var engine: TimerEngine

    @State private var selectedTab: Int = 0 // 0: Timer, 1: Stopwatch

    private let presets: [(label: String, seconds: TimeInterval)] = [
        ("1m", 60),
        ("5m", 300),
        ("10m", 600),
        ("15m", 900),
        ("25m", 1500),
        ("45m", 2700)
    ]

    public init(engine: TimerEngine) {
        self.engine = engine
    }

    public var body: some View {
        VStack(spacing: Spacing.sm) {
            // Mode Picker
            Picker("", selection: $selectedTab) {
                Text("Timer").tag(0)
                Text("Stopwatch").tag(1)
            }
            .pickerStyle(.segmented)
            .frame(width: 160)

            HStack(spacing: Spacing.md) {
                // Time Display
                Text(engine.formattedTime)
                    .font(.system(size: 32, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white)
                    .frame(minWidth: 140)

                // Action Buttons
                VStack(spacing: Spacing.xs) {
                    if selectedTab == 0 {
                        // Timer controls
                        if engine.engineState == .running {
                            Button("Pause") { engine.pause() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.orange))
                        } else if engine.engineState == .paused {
                            Button("Resume") { engine.resume() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.notchAccent))
                        }

                        if engine.engineState != .idle {
                            Button("Cancel") { engine.cancel() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.notchSurface))
                        }
                    } else {
                        // Stopwatch controls
                        if engine.engineState == .running {
                            Button("Stop") { engine.pause() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.notchDestructive))
                        } else if engine.engineState == .paused {
                            Button("Resume") { engine.resume() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.notchAccent))
                        } else {
                            Button("Start") { engine.startStopwatch() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.notchAccent))
                        }

                        if engine.engineState != .idle {
                            Button("Reset") { engine.reset() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.notchSurface))
                        }
                    }
                }
            }

            if selectedTab == 0 {
                // Presets Grid
                HStack(spacing: Spacing.xs) {
                    ForEach(presets, id: \.label) { preset in
                        Button(action: { engine.start(duration: preset.seconds) }) {
                            Text(preset.label)
                                .font(.notchCaption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.notchSurface, in: RoundedRectangle(cornerRadius: CornerRadius.button))
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }

                    // Pomodoro quick button
                    Button(action: { engine.startPomodoro() }) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.red.opacity(0.3), in: RoundedRectangle(cornerRadius: CornerRadius.button))
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                    .help("Start Pomodoro (25m / 5m)")
                }
            }
        }
    }
}

private struct NotchActionButtonStyle: ButtonStyle {
    let backgroundColor: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.notchCaption)
            .fontWeight(.semibold)
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(backgroundColor.opacity(configuration.isPressed ? 0.7 : 1.0), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
    }
}
