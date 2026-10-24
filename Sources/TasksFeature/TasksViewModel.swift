import SwiftData
import Foundation
import Persistence

@MainActor
@Observable
public final class TasksViewModel {
    public var tasks: [TaskModel] = []
    public var searchText: String = ""
    public var showArchived: Bool = false
    public var newTaskTitle: String = ""

    public init() {}

    public var activeTasks: [TaskModel] {
        tasks
            .filter { !$0.isArchived }
            .filter { searchText.isEmpty || $0.title.localizedCaseInsensitiveContains(searchText) }
            .sorted { (a, b) in
                if a.isStarred != b.isStarred {
                    return a.isStarred && !b.isStarred
                }
                if a.isCompleted != b.isCompleted {
                    return !a.isCompleted && b.isCompleted
                }
                return a.createdAt > b.createdAt
            }
    }

    public var archivedTasks: [TaskModel] {
        tasks.filter { $0.isArchived }
    }

    public func loadTasks(context: ModelContext) {
        let descriptor = FetchDescriptor<TaskModel>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        do {
            tasks = try context.fetch(descriptor)
        } catch {
            tasks = []
        }
    }

    public func addTask(context: ModelContext) {
        let trimmed = newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let task = TaskModel(title: trimmed)
        context.insert(task)
        try? context.save()
        tasks.insert(task, at: 0)
        newTaskTitle = ""
    }

    public func toggleComplete(_ task: TaskModel, context: ModelContext) {
        task.isCompleted.toggle()
        try? context.save()
    }

    public func toggleStar(_ task: TaskModel, context: ModelContext) {
        task.isStarred.toggle()
        try? context.save()
    }

    public func archive(_ task: TaskModel, context: ModelContext) {
        task.isArchived = true
        try? context.save()
    }

    public func unarchive(_ task: TaskModel, context: ModelContext) {
        task.isArchived = false
        try? context.save()
    }

    public func deleteTask(_ task: TaskModel, context: ModelContext) {
        context.delete(task)
        try? context.save()
        tasks.removeAll { $0.id == task.id }
    }
}
