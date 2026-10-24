import XCTest
import SwiftData
import Persistence
@testable import NotesFeature

@MainActor
final class NotesFeatureTests: XCTestCase {
    func testNoteCreationAndFiltering() async throws {
        let container = try PersistenceController.makeInMemory()
        let context = ModelContext(container)
        let vm = await NotesViewModel()

        await MainActor.run {
            let note1 = vm.createNote(context: context)
            note1.title = "Groceries"
            note1.body = "Milk, Eggs, Bread"

            let note2 = vm.createNote(context: context)
            note2.title = "Project Ideas"
            note2.body = "Build macOS notch app"
            vm.togglePin(note2, context: context)

            XCTAssertEqual(vm.filteredNotes.count, 2)
            // note2 is pinned, should appear first
            XCTAssertEqual(vm.filteredNotes.first?.title, "Project Ideas")

            // Test search
            vm.searchText = "milk"
            XCTAssertEqual(vm.filteredNotes.count, 1)
            XCTAssertEqual(vm.filteredNotes.first?.title, "Groceries")

            // Test delete
            vm.searchText = ""
            vm.deleteNote(note1, context: context)
            XCTAssertEqual(vm.filteredNotes.count, 1)
        }
    }
}
