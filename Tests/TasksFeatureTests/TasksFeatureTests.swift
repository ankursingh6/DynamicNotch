import XCTest
import SwiftData
import Persistence
@testable import TasksFeature

@MainActor
final class TasksFeatureTests: XCTestCase {
    func testTaskOperations() throws {
        let container = try PersistenceController.makeInMemory()
        let context = ModelContext(container)
        let vm = TasksViewModel()

        vm.newTaskTitle = "Buy Milk"
        vm.addTask(context: context)
        XCTAssertEqual(vm.activeTasks.count, 1)

        guard let task = vm.activeTasks.first else {
            XCTFail("Task should exist")
            return
        }

        // Star task
        vm.toggleStar(task, context: context)
        XCTAssertTrue(task.isStarred)

        // Complete task
        vm.toggleComplete(task, context: context)
        XCTAssertTrue(task.isCompleted)

        // Archive task
        vm.archive(task, context: context)
        XCTAssertEqual(vm.activeTasks.count, 0)
        XCTAssertEqual(vm.archivedTasks.count, 1)

        // Delete task
        vm.deleteTask(task, context: context)
        XCTAssertEqual(vm.archivedTasks.count, 0)
    }
}
