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
        ("25m", 1500)
    ]

    public init(engine: TimerEngine) {
        self.engine = engine
    }

    public var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                // Time Display
                Text(engine.formattedTime)
                    .font(.system(size: 24, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white)
                    .frame(minWidth: 90, alignment: .leading)

                // Controls
                HStack(spacing: 5) {
                    if selectedTab == 0 {
                        if engine.engineState == .finished {
                            Button("Dismiss Alarm") { engine.cancel() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.red))
                        } else if engine.engineState == .running {
                            Button("Pause") { engine.pause() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.orange))
                        } else if engine.engineState == .paused {
                            Button("Resume") { engine.resume() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.notchAccent))
                        }

                        if engine.engineState != .idle && engine.engineState != .finished {
                            Button("Cancel") { engine.cancel() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.notchSurface))
                        }
                    } else {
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

                Spacer(minLength: 0)

                // Mode Picker
                Picker("", selection: $selectedTab) {
                    Text("Timer").tag(0)
                    Text("Stopwatch").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(width: 120)
            }

            if selectedTab == 0 {
                // Presets
                HStack(spacing: 4) {
                    ForEach(presets, id: \.label) { preset in
                        Button(action: { engine.start(duration: preset.seconds) }) {
                            Text(preset.label)
                                .font(.system(size: 10, weight: .medium))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.notchSurface, in: RoundedRectangle(cornerRadius: CornerRadius.button))
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }

                    // Pomodoro quick button
                    Button(action: { engine.startPomodoro() }) {
                        HStack(spacing: 3) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 8))
                            Text("Pomodoro")
                                .font(.system(size: 9, weight: .medium))
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.red.opacity(0.3), in: RoundedRectangle(cornerRadius: CornerRadius.button))
                        .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct NotchActionButtonStyle: ButtonStyle {
    let backgroundColor: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(backgroundColor.opacity(configuration.isPressed ? 0.7 : 1.0), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
    }
}
