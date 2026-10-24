import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import Persistence
import DesignSystem

public struct TrayExpandedView: View {
    @Bindable var store: TrayStore
    let context: ModelContext
    @State private var isTargetedForDrop = false

    public init(store: TrayStore, context: ModelContext) {
        self.store = store
        self.context = context
    }

    public var body: some View {
        VStack(spacing: Spacing.xs) {
            // Action bar
            HStack {
                Text("File Tray (\(store.items.count))")
                    .font(.notchCaption)
                    .foregroundStyle(Color.notchSecondary)

                Spacer()

                Button(action: selectFilesViaOpenPanel) {
                    HStack(spacing: 3) {
                        Image(systemName: "plus")
                        Text("Add Files")
                    }
                    .font(.notchCaption)
                    .foregroundStyle(Color.notchAccent)
                }
                .buttonStyle(.plain)
            }

            if store.items.isEmpty {
                // Dropzone empty state
                VStack(spacing: Spacing.xs) {
                    Image(systemName: "tray.and.arrow.down")
                        .font(.system(size: 24))
                        .foregroundStyle(isTargetedForDrop ? Color.notchAccent : Color.notchSecondary)

                    Text("Drag & drop files, folders, or items here")
                        .font(.notchCaption)
                        .foregroundStyle(Color.notchSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: CornerRadius.button)
                        .strokeBorder(isTargetedForDrop ? Color.notchAccent : Color.notchDivider, style: StrokeStyle(lineWidth: 1.5, dash: [4]))
                )
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: Spacing.xs) {
                        ForEach(store.items, id: \.id) { item in
                            TrayItemView(
                                item: item,
                                onOpen: { store.openItem(item) },
                                onReveal: { store.revealInFinder(item) },
                                onRemove: { store.removeItem(item, context: context) }
                            )
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onDrop(of: [UTType.fileURL], isTargeted: $isTargetedForDrop) { providers in
            handleDrop(providers: providers)
            return true
        }
    }

    private func selectFilesViaOpenPanel() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        if panel.runModal() == .OK {
            for url in panel.urls {
                store.addFile(url: url, context: context)
            }
        }
    }

    private func handleDrop(providers: [NSItemProvider]) {
        for provider in providers {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url = url else { return }
                Task { @MainActor in
                    self.store.addFile(url: url, context: self.context)
                }
            }
        }
    }
}
