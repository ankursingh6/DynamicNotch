import SwiftData
import Foundation
import Persistence

@MainActor
@Observable
public final class NotesViewModel {
    public var notes: [NoteModel] = []
    public var searchText: String = ""
    public var selectedNote: NoteModel? = nil
    private var autosaveTask: Task<Void, Never>? = nil

    public init() {}

    public var filteredNotes: [NoteModel] {
        let sorted = notes.sorted { (a, b) in
            if a.isPinned != b.isPinned {
                return a.isPinned && !b.isPinned
            }
            return a.modifiedAt > b.modifiedAt
        }

        if searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            return sorted
        }

        return sorted.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.body.localizedCaseInsensitiveContains(searchText)
        }
    }

    public func loadNotes(context: ModelContext) {
        let descriptor = FetchDescriptor<NoteModel>(sortBy: [SortDescriptor(\.modifiedAt, order: .reverse)])
        do {
            notes = try context.fetch(descriptor)
            if selectedNote == nil {
                selectedNote = notes.first
            }
        } catch {
            notes = []
        }
    }

    public func createNote(context: ModelContext) -> NoteModel {
        let note = NoteModel(title: "New Note", body: "")
        context.insert(note)
        try? context.save()
        notes.insert(note, at: 0)
        selectedNote = note
        return note
    }

    public func deleteNote(_ note: NoteModel, context: ModelContext) {
        context.delete(note)
        try? context.save()
        notes.removeAll { $0.id == note.id }
        if selectedNote?.id == note.id {
            selectedNote = notes.first
        }
    }

    public func togglePin(_ note: NoteModel, context: ModelContext) {
        note.isPinned.toggle()
        note.modifiedAt = Date()
        try? context.save()
    }

    public func scheduleAutosave(context: ModelContext) {
        autosaveTask?.cancel()
        autosaveTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            try? context.save()
        }
    }
}
