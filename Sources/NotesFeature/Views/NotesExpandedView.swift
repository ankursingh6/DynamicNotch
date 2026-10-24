import SwiftUI
import SwiftData
import Persistence
import DesignSystem

public struct NotesExpandedView: View {
    @Bindable var viewModel: NotesViewModel
    let context: ModelContext

    public init(viewModel: NotesViewModel, context: ModelContext) {
        self.viewModel = viewModel
        self.context = context
    }

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            // Notes Sidebar
            VStack(spacing: Spacing.xs) {
                // Header + Search + New
                HStack {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.notchSecondary)

                    TextField("Search notes...", text: $viewModel.searchText)
                        .textFieldStyle(.plain)
                        .font(.notchCaption)
                        .foregroundStyle(.white)

                    Button(action: { _ = viewModel.createNote(context: context) }) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.notchAccent)
                    }
                    .buttonStyle(.plain)
                }
                .padding(6)
                .background(Color.notchSurface, in: RoundedRectangle(cornerRadius: CornerRadius.button))

                // Notes List
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(viewModel.filteredNotes, id: \.id) { note in
                            NoteRowView(
                                note: note,
                                isSelected: viewModel.selectedNote?.id == note.id,
                                onSelect: { viewModel.selectedNote = note },
                                onTogglePin: { viewModel.togglePin(note, context: context) },
                                onDelete: { viewModel.deleteNote(note, context: context) }
                            )
                        }
                    }
                }
            }
            .frame(width: 120)

            Divider()
                .background(Color.notchDivider)

            // Note Editor
            if let selected = viewModel.selectedNote {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    TextField("Title", text: Binding(
                        get: { selected.title },
                        set: {
                            selected.title = $0
                            selected.modifiedAt = Date()
                            viewModel.scheduleAutosave(context: context)
                        }
                    ))
                    .textFieldStyle(.plain)
                    .font(.notchTitle)
                    .foregroundStyle(.white)

                    TextEditor(text: Binding(
                        get: { selected.body },
                        set: {
                            selected.body = $0
                            selected.modifiedAt = Date()
                            viewModel.scheduleAutosave(context: context)
                        }
                    ))
                    .font(.notchBody)
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
                    .foregroundStyle(.white.opacity(0.9))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: Spacing.xs) {
                    Image(systemName: "note.text")
                        .font(.system(size: 24))
                        .foregroundStyle(Color.notchSecondary)
                    Text("No Note Selected")
                        .font(.notchCaption)
                        .foregroundStyle(Color.notchSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

private struct NoteRowView: View {
    let note: NoteModel
    let isSelected: Bool
    let onSelect: () -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 4) {
                if note.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 8))
                        .foregroundStyle(Color.orange)
                }

                Text(note.title.isEmpty ? "Untitled" : note.title)
                    .font(.notchCaption)
                    .foregroundStyle(isSelected ? .white : Color.notchSecondary)
                    .lineLimit(1)

                Spacer(minLength: 0)

                if isHovered {
                    Button(action: onTogglePin) {
                        Image(systemName: note.isPinned ? "pin.slash" : "pin")
                            .font(.system(size: 8))
                            .foregroundStyle(Color.notchSecondary)
                    }
                    .buttonStyle(.plain)

                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .font(.system(size: 8))
                            .foregroundStyle(Color.notchDestructive)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(
                isSelected ? Color.notchAccent.opacity(0.2) : (isHovered ? Color.notchSurface : Color.clear),
                in: RoundedRectangle(cornerRadius: CornerRadius.button)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
