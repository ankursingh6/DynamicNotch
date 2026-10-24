import XCTest
import SwiftData
@testable import Persistence

@MainActor
final class PersistenceTests: XCTestCase {
    func testInMemoryContainerCreation() throws {
        let container = try PersistenceController.makeInMemory()
        let context = ModelContext(container)

        let note = NoteModel(title: "Test Note", body: "Test Body")
        context.insert(note)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<NoteModel>())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.title, "Test Note")
    }

    func testTaskModelPersistence() throws {
        let container = try PersistenceController.makeInMemory()
        let context = ModelContext(container)

        let task = TaskModel(title: "Complete PR", isCompleted: false, isStarred: true)
        context.insert(task)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<TaskModel>())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertTrue(fetched.first?.isStarred ?? false)
        XCTAssertFalse(fetched.first?.isCompleted ?? true)
    }

    func testTrayItemModelPersistence() throws {
        let container = try PersistenceController.makeInMemory()
        let context = ModelContext(container)

        let item = TrayItemModel(displayName: "Document.pdf", urlString: "/tmp/doc.pdf", sortIndex: 0)
        context.insert(item)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<TrayItemModel>())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.displayName, "Document.pdf")
    }
}
