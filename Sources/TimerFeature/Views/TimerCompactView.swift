import SwiftUI
import DesignSystem

public struct TimerCompactView: View {
    @Bindable var engine: TimerEngine

    public init(engine: TimerEngine) {
        self.engine = engine
    }

    public var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "timer")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(engine.engineState == .running ? Color.orange : Color.notchSecondary)

            Text(engine.formattedTime)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)
        }
    }
}
