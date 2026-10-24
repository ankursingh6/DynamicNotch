import SwiftUI
import SwiftData
import Persistence
import DesignSystem

public struct TasksExpandedView: View {
    @Bindable var viewModel: TasksViewModel
    let context: ModelContext

    public init(viewModel: TasksViewModel, context: ModelContext) {
        self.viewModel = viewModel
        self.context = context
    }

    public var body: some View {
        VStack(spacing: Spacing.xs) {
            // Add Task Field
            HStack(spacing: Spacing.xs) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.notchAccent)

                TextField("Add a task...", text: $viewModel.newTaskTitle)
                    .textFieldStyle(.plain)
                    .font(.notchBody)
                    .foregroundStyle(.white)
                    .onSubmit {
                        viewModel.addTask(context: context)
                    }

                if !viewModel.newTaskTitle.isEmpty {
                    Button("Add") {
                        viewModel.addTask(context: context)
                    }
                    .buttonStyle(.plain)
                    .font(.notchCaption)
                    .foregroundStyle(Color.notchAccent)
                }
            }
            .padding(6)
            .background(Color.notchSurface, in: RoundedRectangle(cornerRadius: CornerRadius.button))

            // Task List
            ScrollView {
                LazyVStack(spacing: 2) {
                    if viewModel.activeTasks.isEmpty {
                        VStack(spacing: Spacing.xs) {
                            Text("No pending tasks 🎉")
                                .font(.notchCaption)
                                .foregroundStyle(Color.notchSecondary)
                        }
                        .padding(.top, Spacing.md)
                    } else {
                        ForEach(viewModel.activeTasks, id: \.id) { task in
                            TaskRowView(
                                task: task,
                                onToggleComplete: { viewModel.toggleComplete(task, context: context) },
                                onToggleStar: { viewModel.toggleStar(task, context: context) },
                                onArchive: { viewModel.archive(task, context: context) },
                                onDelete: { viewModel.deleteTask(task, context: context) }
                            )
                        }
                    }

                    if !viewModel.archivedTasks.isEmpty {
                        DisclosureGroup(
                            isExpanded: $viewModel.showArchived,
                            content: {
                                ForEach(viewModel.archivedTasks, id: \.id) { task in
                                    TaskRowView(
                                        task: task,
                                        onToggleComplete: { viewModel.toggleComplete(task, context: context) },
                                        onToggleStar: { viewModel.toggleStar(task, context: context) },
                                        onArchive: { viewModel.unarchive(task, context: context) },
                                        onDelete: { viewModel.deleteTask(task, context: context) }
                                    )
                                }
                            },
                            label: {
                                Text("Archived (\(viewModel.archivedTasks.count))")
                                    .font(.notchCaption)
                                    .foregroundStyle(Color.notchSecondary)
                            }
                        )
                        .padding(.top, 4)
                    }
                }
            }
        }
    }
}
