import SwiftUI
import FeatureRegistry

// MARK: – Collapsed pill

/// Shown when the notch is resting. Displays the active compact activity
/// (media, timer) or the subtle sleek bottom handle.
struct NotchCollapsedView: View {
    @ObservedObject var registry: FeatureRegistry

    var body: some View {
        HStack(spacing: 0) {
            if let activeID = registry.activeFeatureID,
               let view = registry.compactView(for: activeID) {
                view
            } else {
                // Idle notch indicator: sleek subtle glowing accent line at the bottom rim of the notch
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color.clear, Color.white.opacity(0.35), Color.clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: 44, height: 2.5)
                        .padding(.bottom, 2)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: – Compact activity pill

/// A slightly larger pill showing a quick-glance live activity.
struct NotchCompactActivityView: View {
    @ObservedObject var registry: FeatureRegistry

    var body: some View {
        HStack(spacing: 8) {
            if let id = registry.activeFeatureID,
               let view = registry.compactView(for: id) {
                view
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
