import SwiftUI
import FeatureRegistry
import Diagnostics

@MainActor
public final class CalendarFeature: FeatureModule {
    public static let id: FeatureID = .calendar
    public var displayName: String { "Calendar" }
    public var symbolName: String { "calendar" }

    public let store = CalendarStore()

    public init() {}

    public func activate() async {
        store.startObservingChanges()
        await store.refresh()
    }

    public func deactivate() async {
        store.stopObservingChanges()
    }

    public func makeExpandedView() -> AnyView {
        AnyView(CalendarExpandedView(store: store))
    }

    public func makeCompactView() -> AnyView? {
        guard let next = store.nextEvent else { return nil }
        let diff = next.startDate.timeIntervalSince(Date())
        guard diff > 0 && diff < 3600 else { return nil } // within 1 hour
        let mins = max(1, Int(diff / 60))

        return AnyView(
            HStack(spacing: 4) {
                Image(systemName: "calendar")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.red)
                Text("In \(mins)m: \(next.title ?? "Event")")
                    .font(.system(size: 10))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
        )
    }
}
