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
        // Start the shared monitor once — it runs for the lifetime of the app
        monitor.startMonitoring()
    }

    public func activate() async {
        // Ensure monitoring is running (idempotent — startMonitoring guards against double-start)
        monitor.startMonitoring()
    }

    public func deactivate() async {
        // Do NOT stop the shared monitor — other parts of the app (collapsed notch live activity)
        // rely on it continuously. Monitoring persists until the app quits.
    }

    public func makeExpandedView() -> AnyView {
        AnyView(MediaExpandedView(monitor: monitor))
    }

    public func makeCompactView() -> AnyView? {
        guard monitor.isPlaying || !monitor.title.isEmpty else { return nil }
        return AnyView(MediaCompactView(monitor: monitor))
    }
}
