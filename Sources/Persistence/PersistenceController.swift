import SwiftData
import Diagnostics

// MARK: – PersistenceController

/// Singleton that owns the SwiftData ModelContainer shared across all features.
/// All features fetch from the same `ModelContext` (mainContext) on the main actor.
@MainActor
public final class PersistenceController {

    public static let shared = PersistenceController()

    public let container: ModelContainer
    public var mainContext: ModelContext { container.mainContext }

    private let log = AppLogger(category: "Persistence")

    private init() {
        let schema = Schema([
            NoteModel.self,
            TaskModel.self,
            TrayItemModel.self,
            TimerPresetModel.self,
        ])
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            allowsSave: true
        )
        do {
            container = try ModelContainer(for: schema, configurations: config)
            log.info("SwiftData container initialised at: \(container.configurations.first?.url?.path ?? "unknown")")
        } catch {
            log.fault("Fatal: could not create SwiftData container: \(error)")
            fatalError("SwiftData initialisation failed: \(error)")
        }
    }

    // MARK: – In-memory container for tests

    public static func makeInMemory() throws -> ModelContainer {
        let schema = Schema([
            NoteModel.self,
            TaskModel.self,
            TrayItemModel.self,
            TimerPresetModel.self,
        ])
        return try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    // MARK: – Save helper

    public func save() {
        guard mainContext.hasChanges else { return }
        do {
            try mainContext.save()
        } catch {
            log.error("Failed to save context: \(error)")
        }
    }
}
