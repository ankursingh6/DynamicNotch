import Foundation
import AppKit
import UniformTypeIdentifiers
import Persistence
import Diagnostics
import SwiftData

public struct TrayItem: Identifiable, Sendable {
    public let id: UUID
    public let displayName: String
    public let url: URL?
    public var icon: NSImage? {
        guard let url = url else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
    public let fileSize: String?
    public let addedAt: Date
    public var sortIndex: Int

    public init(id: UUID, displayName: String, url: URL?, fileSize: String?, addedAt: Date, sortIndex: Int) {
        self.id = id
        self.displayName = displayName
        self.url = url
        self.fileSize = fileSize
        self.addedAt = addedAt
        self.sortIndex = sortIndex
    }
}

@MainActor
@Observable
public final class TrayStore {
    public var items: [TrayItem] = []
    private let log = AppLogger(category: "TrayFeature")

    public init() {}

    public func loadItems(context: ModelContext) {
        let descriptor = FetchDescriptor<TrayItemModel>(sortBy: [SortDescriptor(\.sortIndex)])
        do {
            let models = try context.fetch(descriptor)
            items = models.compactMap { model in
                let url = resolveBookmark(model.bookmarkData) ?? URL(string: model.urlString)
                let size = url.flatMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize }.map { formatSize($0) }
                return TrayItem(
                    id: model.id,
                    displayName: model.displayName,
                    url: url,
                    fileSize: size,
                    addedAt: model.addedAt,
                    sortIndex: model.sortIndex
                )
            }
        } catch {
            items = []
        }
    }

    public func addFile(url: URL, context: ModelContext) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let bookmark = try? url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess])
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { formatSize($0) }

        let model = TrayItemModel(
            displayName: url.lastPathComponent,
            bookmarkData: bookmark,
            urlString: url.absoluteString,
            sortIndex: items.count
        )
        context.insert(model)
        try? context.save()

        let item = TrayItem(
            id: model.id,
            displayName: model.displayName,
            url: url,
            fileSize: size,
            addedAt: model.addedAt,
            sortIndex: model.sortIndex
        )
        items.append(item)
        log.info("Added file to tray: \(url.lastPathComponent)")
    }

    public func removeItem(_ item: TrayItem, context: ModelContext) {
        let targetId = item.id
        let descriptor = FetchDescriptor<TrayItemModel>(predicate: #Predicate { $0.id == targetId })
        if let model = try? context.fetch(descriptor).first {
            context.delete(model)
            try? context.save()
        }
        items.removeAll { $0.id == item.id }
    }

    public func openItem(_ item: TrayItem) {
        guard let url = item.url else { return }
        let accessed = url.startAccessingSecurityScopedResource()
        NSWorkspace.shared.open(url)
        if accessed { url.stopAccessingSecurityScopedResource() }
    }

    public func revealInFinder(_ item: TrayItem) {
        guard let url = item.url else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private func resolveBookmark(_ data: Data?) -> URL? {
        guard let data = data else { return nil }
        var isStale = false
        return try? URL(resolvingBookmarkData: data, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &isStale)
    }

    private func formatSize(_ bytes: Int) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
}
