import SwiftUI
import DesignSystem

public struct TrayItemView: View {
    let item: TrayItem
    let onOpen: () -> Void
    let onReveal: () -> Void
    let onRemove: () -> Void

    @State private var isHovered = false

    public init(
        item: TrayItem,
        onOpen: @escaping () -> Void,
        onReveal: @escaping () -> Void,
        onRemove: @escaping () -> Void
    ) {
        self.item = item
        self.onOpen = onOpen
        self.onReveal = onReveal
        self.onRemove = onRemove
    }

    public var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 2) {
                if let icon = item.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 36, height: 36)
                } else {
                    Image(systemName: "doc")
                        .font(.system(size: 28))
                        .foregroundStyle(Color.notchSecondary)
                        .frame(width: 36, height: 36)
                }

                Text(item.displayName)
                    .font(.system(size: 10))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.middle)

                if let size = item.fileSize {
                    Text(size)
                        .font(.system(size: 8))
                        .foregroundStyle(Color.notchSecondary)
                }
            }
            .frame(width: 76, height: 74)
            .padding(4)
            .background(isHovered ? Color.notchSurface : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: CornerRadius.button))

            if isHovered {
                HStack(spacing: 2) {
                    Button(action: onOpen) {
                        Image(systemName: "arrow.up.forward.square")
                            .font(.system(size: 9))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)

                    Button(action: onRemove) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(Color.notchDestructive)
                    }
                    .buttonStyle(.plain)
                }
                .padding(3)
            }
        }
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { onOpen() }
        .contextMenu {
            Button("Open", action: onOpen)
            Button("Reveal in Finder", action: onReveal)
            Divider()
            Button("Remove from Tray", action: onRemove)
        }
        .onDrag {
            if let url = item.url {
                return NSItemProvider(contentsOf: url) ?? NSItemProvider()
            }
            return NSItemProvider()
        }
    }
}
