import SwiftUI
import SwiftData
import Persistence
import DesignSystem

public struct TaskRowView: View {
    let task: TaskModel
    let onToggleComplete: () -> Void
    let onToggleStar: () -> Void
    let onArchive: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    public init(
        task: TaskModel,
        onToggleComplete: @escaping () -> Void,
        onToggleStar: @escaping () -> Void,
        onArchive: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.task = task
        self.onToggleComplete = onToggleComplete
        self.onToggleStar = onToggleStar
        self.onArchive = onArchive
        self.onDelete = onDelete
    }

    public var body: some View {
        HStack(spacing: Spacing.xs) {
            Button(action: onToggleComplete) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 13))
                    .foregroundStyle(task.isCompleted ? Color.notchAccent : Color.notchSecondary)
            }
            .buttonStyle(.plain)

            Text(task.title)
                .font(.notchBody)
                .foregroundStyle(task.isCompleted ? Color.notchSecondary : .white)
                .strikethrough(task.isCompleted, color: Color.notchSecondary)
                .lineLimit(1)

            Spacer(minLength: 0)

            Button(action: onToggleStar) {
                Image(systemName: task.isStarred ? "star.fill" : "star")
                    .font(.system(size: 11))
                    .foregroundStyle(task.isStarred ? Color.yellow : Color.notchSecondary.opacity(0.6))
            }
            .buttonStyle(.plain)

            if isHovered {
                Button(action: onArchive) {
                    Image(systemName: "archivebox")
                        .font(.system(size: 10))
                        .foregroundStyle(Color.notchSecondary)
                }
                .buttonStyle(.plain)

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 10))
                        .foregroundStyle(Color.notchDestructive)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(isHovered ? Color.notchSurface : Color.clear, in: RoundedRectangle(cornerRadius: CornerRadius.button))
        .onHover { isHovered = $0 }
    }
}
