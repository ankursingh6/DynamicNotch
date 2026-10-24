import SwiftUI
import FeatureRegistry
import Persistence
import Diagnostics

@MainActor
public final class NotesFeature: FeatureModule {
    public static let id: FeatureID = .notes
    public var displayName: String { "Notes" }
    public var symbolName: String { "note.text" }

    public let viewModel = NotesViewModel()

    public init() {}

    public func activate() async {
        viewModel.loadNotes(context: PersistenceController.shared.mainContext)
    }

    public func deactivate() async {}

    public func makeExpandedView() -> AnyView {
        AnyView(NotesExpandedView(viewModel: viewModel, context: PersistenceController.shared.mainContext))
    }

    public func makeCompactView() -> AnyView? {
        nil
    }
}
