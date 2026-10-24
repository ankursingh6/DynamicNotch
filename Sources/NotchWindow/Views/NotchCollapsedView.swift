import SwiftUI
import FeatureRegistry

// MARK: – Collapsed pill

/// Shown when the notch is resting. Displays the active compact activity
/// (media, timer) or the two indicator dots.
struct NotchCollapsedView: View {
    @ObservedObject var registry: FeatureRegistry

    var body: some View {
        HStack(spacing: 6) {
            if let activeID = registry.activeFeatureID,
               let view = registry.compactView(for: activeID) {
                view
            } else {
                // Default: camera + mic indicator dots
                Circle()
                    .fill(Color(nsColor: .systemGreen).opacity(0.85))
                    .frame(width: 7, height: 7)
                Circle()
                    .fill(Color(nsColor: .systemOrange).opacity(0.85))
                    .frame(width: 7, height: 7)
            }
        }
    }
}

// MARK: – Compact activity pill

/// A slightly larger pill showing a quick-glance live activity.
struct NotchCompactActivityView: View {
    @ObservedObject var registry: FeatureRegistry

    var body: some View {
        HStack(spacing: 10) {
            if let id = registry.activeFeatureID,
               let view = registry.compactView(for: id) {
                view
            }
        }
        .padding(.horizontal, 14)
    }
}
