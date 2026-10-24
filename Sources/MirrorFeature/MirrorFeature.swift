import SwiftUI
import FeatureRegistry
import Diagnostics

@MainActor
public final class MirrorFeature: FeatureModule {
    public static let id: FeatureID = .mirror
    public var displayName: String { "Mirror" }
    public var symbolName: String { "camera.viewfinder" }

    public let session = CameraSession()

    public init() {}

    public func activate() async {
        await session.requestAccess()
        if session.authState == .authorized {
            await session.startSession()
        }
    }

    public func deactivate() async {
        session.stopSession() // ALWAYS release camera hardware when closed
    }

    public func makeExpandedView() -> AnyView {
        AnyView(MirrorExpandedView(session: session))
    }

    public func makeCompactView() -> AnyView? {
        nil
    }
}
