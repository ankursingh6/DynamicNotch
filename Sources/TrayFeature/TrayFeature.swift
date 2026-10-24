import SwiftUI
import FeatureRegistry
import Persistence
import Diagnostics

@MainActor
public final class TrayFeature: FeatureModule {
    public static let id: FeatureID = .tray
    public var displayName: String { "File Tray" }
    public var symbolName: String { "tray.full" }

    public let store = TrayStore()

    public init() {}

    public func activate() async {
        store.loadItems(context: PersistenceController.shared.mainContext)
    }

    public func deactivate() async {}

    public func makeExpandedView() -> AnyView {
        AnyView(TrayExpandedView(store: store, context: PersistenceController.shared.mainContext))
    }

    public func makeCompactView() -> AnyView? {
        guard !store.items.isEmpty else { return nil }
        return AnyView(
            HStack(spacing: 4) {
                Image(systemName: "tray.full.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(Color.notchAccent)
                Text("\(store.items.count)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
            }
        )
    }
}
