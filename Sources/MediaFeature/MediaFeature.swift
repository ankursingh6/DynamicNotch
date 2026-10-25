import SwiftUI
import FeatureRegistry
import Diagnostics

@MainActor
public final class MediaFeature: FeatureModule {
    public static let id: FeatureID = .media
    public var displayName: String { "Media" }
    public var symbolName: String { "music.note" }

    public let monitor = MediaSessionMonitor.shared

    public init() {
        monitor.startMonitoring()
    }

    public func activate() async {
        monitor.startMonitoring()
    }

    public func deactivate() async {
        monitor.stopMonitoring()
    }

    public func makeExpandedView() -> AnyView {
        AnyView(MediaExpandedView(monitor: monitor))
    }

    public func makeCompactView() -> AnyView? {
        guard monitor.isPlaying || !monitor.title.isEmpty else { return nil }
        return AnyView(MediaCompactView(monitor: monitor))
    }
}
