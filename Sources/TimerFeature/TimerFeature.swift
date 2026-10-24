import SwiftUI
import FeatureRegistry
import Diagnostics

@MainActor
public final class TimerFeature: FeatureModule {
    public static let id: FeatureID = .timer
    public var displayName: String { "Timer" }
    public var symbolName: String { "timer" }

    public let engine: TimerEngine

    public init(engine: TimerEngine = .shared) {
        self.engine = engine
    }

    public func activate() async {}
    public func deactivate() async {}

    public func makeExpandedView() -> AnyView {
        AnyView(TimerExpandedView(engine: engine))
    }

    public func makeCompactView() -> AnyView? {
        guard engine.engineState != .idle else { return nil }
        return AnyView(TimerCompactView(engine: engine))
    }
}
