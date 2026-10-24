import SwiftData
import Foundation

// MARK: – Note

@Model
public final class NoteModel {
    public var id: UUID
    public var title: String
    public var body: String
    public var isPinned: Bool
    public var createdAt: Date
    public var modifiedAt: Date

    public init(
        id: UUID = UUID(),
        title: String = "",
        body: String = "",
        isPinned: Bool = false,
        createdAt: Date = Date(),
        modifiedAt: Date = Date()
    ) {
        self.id         = id
        self.title      = title
        self.body       = body
        self.isPinned   = isPinned
        self.createdAt  = createdAt
        self.modifiedAt = modifiedAt
    }
}

// MARK: – Task

@Model
public final class TaskModel {
    public var id: UUID
    public var title: String
    public var isCompleted: Bool
    public var isStarred: Bool
    public var isArchived: Bool
    public var dueDate: Date?
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        isCompleted: Bool = false,
        isStarred: Bool = false,
        isArchived: Bool = false,
        dueDate: Date? = nil,
        createdAt: Date = Date()
    ) {
        self.id          = id
        self.title       = title
        self.isCompleted = isCompleted
        self.isStarred   = isStarred
        self.isArchived  = isArchived
        self.dueDate     = dueDate
        self.createdAt   = createdAt
    }
}

// MARK: – TrayItem

@Model
public final class TrayItemModel {
    public var id: UUID
    public var displayName: String
    /// Security-scoped bookmark data for re-accessing the file after restart.
    public var bookmarkData: Data?
    /// Original URL path (for display; may become stale).
    public var urlString: String
    public var addedAt: Date
    /// Sort order within the tray.
    public var sortIndex: Int

    public init(
        id: UUID = UUID(),
        displayName: String,
        bookmarkData: Data? = nil,
        urlString: String,
        addedAt: Date = Date(),
        sortIndex: Int = 0
    ) {
        self.id          = id
        self.displayName = displayName
        self.bookmarkData = bookmarkData
        self.urlString   = urlString
        self.addedAt     = addedAt
        self.sortIndex   = sortIndex
    }
}

// MARK: – TimerPreset

@Model
public final class TimerPresetModel {
    public var id: UUID
    public var label: String
    /// Duration in seconds.
    public var duration: TimeInterval
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        label: String,
        duration: TimeInterval,
        createdAt: Date = Date()
    ) {
        self.id        = id
        self.label     = label
        self.duration  = duration
        self.createdAt = createdAt
    }
}
