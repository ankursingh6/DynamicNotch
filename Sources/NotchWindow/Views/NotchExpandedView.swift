import SwiftUI
import FeatureRegistry
import DesignSystem

// MARK: – Expanded notch panel

/// The full expanded view. Shows a tab bar for registered features on the
/// left and the active feature's content view on the right.
struct NotchExpandedView: View {

    @ObservedObject var stateMachine: NotchStateMachine
    @ObservedObject var registry: FeatureRegistry

    @State private var selectedID: FeatureID? = nil

    var body: some View {
        HStack(spacing: 0) {
            // ── Feature tab rail ─────────────────────────────────────────
            VStack(spacing: 2) {
                ForEach(registry.allModules(), id: \.id) { module in
                    FeatureTabButton(
                        symbolName: module.symbolName,
                        label: module.displayName,
                        isSelected: selectedID == module.id
                    ) {
                        selectFeature(module.id)
                    }
                }
                Spacer(minLength: 0)
                // Close button
                Button {
                    withAnimation(.notchSpring) {
                        stateMachine.userRequestedCollapse()
                        stateMachine.collapseDidComplete()
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(width: 26, height: 26)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 6)
            }
            .frame(width: 40)
            .padding(.vertical, 8)

            Divider()
                .background(Color.notchDivider)

            // ── Feature content ───────────────────────────────────────────
            Group {
                if let id = selectedID,
                   let view = registry.expandedView(for: id) {
                    view
                        .id(id)   // forces SwiftUI to recreate on switch
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                } else {
                    placeholderView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(Spacing.md)
        }
        .onAppear {
            // Auto-select first feature or current active one.
            if let active = registry.activeFeatureID {
                selectedID = active
            } else if let first = registry.registeredIDs.first {
                selectFeature(first)
            }
        }
    }

    private func selectFeature(_ id: FeatureID) {
        selectedID = id
        Task { await registry.activate(id) }
    }

    private var placeholderView: some View {
        VStack(spacing: Spacing.sm) {
            Image(systemName: "square.grid.2x2")
                .font(.system(size: IconSize.large))
                .foregroundStyle(.white.opacity(0.3))
            Text("Select a feature")
                .font(.notchBody)
                .foregroundStyle(.white.opacity(0.4))
        }
    }
}

// MARK: – Tab button

private struct FeatureTabButton: View {
    let symbolName: String
    let label: String
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbolName)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isSelected ? .white : .white.opacity(0.45))
                .frame(width: 28, height: 28)
                .background(
                    isSelected
                        ? Color.notchAccent.opacity(0.25)
                        : (isHovered ? Color.white.opacity(0.08) : .clear),
                    in: RoundedRectangle(cornerRadius: CornerRadius.button, style: .continuous)
                )
                .scaleEffect(isHovered ? 1.08 : 1.0)
                .animation(.notchSnap, value: isHovered)
        }
        .buttonStyle(.plain)
        .help(label)
        .onHover { isHovered = $0 }
    }
}
