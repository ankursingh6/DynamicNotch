import SwiftUI
import FeatureRegistry
import Persistence
import Diagnostics

@MainActor
public final class TasksFeature: FeatureModule {
    public static let id: FeatureID = .tasks
    public var displayName: String { "Tasks" }
    public var symbolName: String { "checkmark.circle" }

    public let viewModel = TasksViewModel()

    public init() {}

    public func activate() async {
        viewModel.loadTasks(context: PersistenceController.shared.mainContext)
    }

    public func deactivate() async {}

    public func makeExpandedView() -> AnyView {
        AnyView(TasksExpandedView(viewModel: viewModel, context: PersistenceController.shared.mainContext))
    }

    public func makeCompactView() -> AnyView? {
        nil
    }
}
