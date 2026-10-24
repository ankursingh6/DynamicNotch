import SwiftUI
import DesignSystem

public struct TimerExpandedView: View {
    @Bindable var engine: TimerEngine

    @State private var selectedTab: Int = 0 // 0: Timer, 1: Stopwatch
    @State private var isCustomMode: Bool = false
    @State private var customHours: Int = 0
    @State private var customMinutes: Int = 10
    @State private var customSeconds: Int = 0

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

    private var customTotalSeconds: Int {
        customHours * 3600 + customMinutes * 60 + customSeconds
    }

    private var displayTime: String {
        if selectedTab == 0 && isCustomMode && engine.engineState == .idle {
            if customHours > 0 {
                return String(format: "%d:%02d:%02d", customHours, customMinutes, customSeconds)
            } else {
                return String(format: "%02d:%02d", customMinutes, customSeconds)
            }
        }
        return engine.formattedTime
    }

    private func addCustom(hours: Int = 0, minutes: Int = 0, seconds: Int = 0) {
        let currentTotal = customTotalSeconds
        let delta = (hours * 3600) + (minutes * 60) + seconds
        let newTotal = max(0, min(currentTotal + delta, 99 * 3600 + 59 * 60 + 59))
        customHours = newTotal / 3600
        customMinutes = (newTotal % 3600) / 60
        customSeconds = newTotal % 60
    }

    public var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                // Time Display
                Text(displayTime)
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
                            Button("+1m") { engine.addTime(60) }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.white.opacity(0.15)))
                            Button("+5m") { engine.addTime(300) }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.white.opacity(0.15)))
                            Button("Cancel") { engine.cancel() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.notchSurface))
                        } else if engine.engineState == .paused {
                            Button("Resume") { engine.resume() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.notchAccent))
                            Button("+1m") { engine.addTime(60) }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.white.opacity(0.15)))
                            Button("Cancel") { engine.cancel() }
                                .buttonStyle(NotchActionButtonStyle(backgroundColor: Color.notchSurface))
                        } else if isCustomMode {
                            Button("Start") {
                                if customTotalSeconds > 0 {
                                    engine.start(duration: TimeInterval(customTotalSeconds))
                                    isCustomMode = false
                                }
                            }
                            .buttonStyle(NotchActionButtonStyle(backgroundColor: customTotalSeconds > 0 ? Color.notchAccent : Color.notchSurface))
                            .disabled(customTotalSeconds == 0)

                            Button("Presets") {
                                withAnimation(.notchSnap) {
                                    isCustomMode = false
                                }
                            }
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
                if isCustomMode && engine.engineState == .idle {
                    // Custom Timer Builder Row
                    HStack(spacing: 5) {
                        // Steppers: Hours, Minutes, Seconds
                        HStack(spacing: 2) {
                            CustomUnitStepper(
                                value: customHours,
                                unit: "h",
                                canDecrement: customTotalSeconds >= 3600,
                                onIncrement: { addCustom(hours: 1) },
                                onDecrement: { addCustom(hours: -1) }
                            )

                            Text(":")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color.white.opacity(0.5))

                            CustomUnitStepper(
                                value: customMinutes,
                                unit: "m",
                                canDecrement: customTotalSeconds >= 60,
                                onIncrement: { addCustom(minutes: 1) },
                                onDecrement: { addCustom(minutes: -1) }
                            )

                            Text(":")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color.white.opacity(0.5))

                            CustomUnitStepper(
                                value: customSeconds,
                                unit: "s",
                                canDecrement: customTotalSeconds > 0,
                                onIncrement: { addCustom(seconds: 1) },
                                onDecrement: { addCustom(seconds: -1) }
                            )
                        }

                        Divider()
                            .frame(height: 12)
                            .background(Color.white.opacity(0.2))

                        // Quick add chips
                        HStack(spacing: 3) {
                            QuickAddChip(label: "+30s") { addCustom(seconds: 30) }
                            QuickAddChip(label: "+1m") { addCustom(minutes: 1) }
                            QuickAddChip(label: "+5m") { addCustom(minutes: 5) }
                            QuickAddChip(label: "+10m") { addCustom(minutes: 10) }
                            QuickAddChip(label: "Clear") {
                                customHours = 0
                                customMinutes = 0
                                customSeconds = 0
                            }
                        }
                    }
                } else {
                    // Presets Row + Custom Button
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

                        // Custom timer entry button
                        Button(action: {
                            withAnimation(.notchSnap) {
                                isCustomMode = true
                            }
                        }) {
                            HStack(spacing: 3) {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.system(size: 8, weight: .bold))
                                Text("Custom ⏱")
                                    .font(.system(size: 9, weight: .semibold))
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.notchAccent.opacity(0.22), in: RoundedRectangle(cornerRadius: CornerRadius.button))
                            .foregroundStyle(Color.notchAccent)
                            .overlay(
                                RoundedRectangle(cornerRadius: CornerRadius.button)
                                    .strokeBorder(Color.notchAccent.opacity(0.4), lineWidth: 0.8)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

private struct CustomUnitStepper: View {
    let value: Int
    let unit: String
    let canDecrement: Bool
    let onIncrement: () -> Void
    let onDecrement: () -> Void

    var body: some View {
        HStack(spacing: 1) {
            Button(action: onDecrement) {
                Image(systemName: "minus")
                    .font(.system(size: 7, weight: .bold))
                    .frame(width: 14, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(canDecrement ? Color.white : Color.white.opacity(0.2))
            .disabled(!canDecrement)

            Text(String(format: "%02d%@", value, unit))
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)
                .frame(minWidth: 24)

            Button(action: onIncrement) {
                Image(systemName: "plus")
                    .font(.system(size: 7, weight: .bold))
                    .frame(width: 14, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.white)
        }
        .padding(.horizontal, 2)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 5))
    }
}

private struct QuickAddChip: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 9, weight: .medium))
                .padding(.horizontal, 5)
                .padding(.vertical, 2.5)
                .background(Color.notchSurface, in: RoundedRectangle(cornerRadius: CornerRadius.button))
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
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
