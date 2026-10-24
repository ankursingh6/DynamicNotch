import SwiftUI
import FeatureRegistry
import DesignSystem

// MARK: – NotchContainerView

/// The root SwiftUI view rendered inside NotchPanel.
/// Anchors the dynamic pill directly to the top display bezel.
struct NotchContainerView: View {

    @ObservedObject var stateMachine: NotchStateMachine
    @ObservedObject var registry: FeatureRegistry
    let geometry: NotchGeometry

    private var isMirrorActive: Bool {
        registry.activeFeatureID == .mirror
    }

    // Derived pill geometry
    private var pillWidth: CGFloat {
        switch stateMachine.state {
        case .collapsed, .collapsing:
            return geometry.hasPhysicalNotch ? (geometry.notchWidth + 4) : 170
        case .hovered:
            return max(220, geometry.notchWidth + 30)
        case .expanding, .expanded:
            return isMirrorActive ? 660 : 460
        case .compactActivity:
            return 260
        }
    }

    private var pillHeight: CGFloat {
        switch stateMachine.state {
        case .collapsed, .collapsing:
            return geometry.hasPhysicalNotch ? (geometry.notchHeight + 1) : 32
        case .hovered:
            return geometry.notchHeight + 6
        case .expanding, .expanded:
            return isMirrorActive ? 320 : 160
        case .compactActivity:
            return 42
        }
    }

    private var cornerRadius: CGFloat {
        switch stateMachine.state {
        case .collapsed, .collapsing:
            return 10
        case .hovered:
            return 14
        case .expanding, .expanded:
            return isMirrorActive ? 28 : 20
        case .compactActivity:
            return 18
        }
    }

    private var pillShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: cornerRadius,
            bottomTrailingRadius: cornerRadius,
            topTrailingRadius: 0,
            style: .continuous
        )
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var spring: Animation {
        reduceMotion ? .linear(duration: 0.12) : .notchSpring
    }

    var body: some View {
        VStack(spacing: 0) {
            pillContent
                .frame(width: pillWidth, height: pillHeight)
                .contentShape(pillShape)
                .background(Color.notchBackground)
                .clipShape(pillShape)
                .overlay(
                    pillShape
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8)
                )
                .shadow(color: .black.opacity(0.45), radius: 16, y: 8)
                .animation(spring, value: stateMachine.state)
                .animation(spring, value: registry.activeFeatureID)
                // Gestures
                .onTapGesture { handleTap() }
                .onHover { inside in
                    if inside { stateMachine.hoverEntered() }
                    else      { stateMachine.hoverExited()  }
                }
                .gesture(swipeGesture)

            Spacer(minLength: 0)
        }
        .frame(
            width: geometry.canvasSize.width,
            height: geometry.canvasSize.height,
            alignment: .top
        )
        .onChange(of: stateMachine.state) { _, newState in
            if newState != .expanded && newState != .expanding {
                // When notch closes, collapses, or minimizes, immediately stop camera!
                Task {
                    await registry.deactivate(.mirror)
                }
                if registry.activeFeatureID == .mirror {
                    registry.setActiveFeatureIDSync(.media)
                }
            }
        }
    }

    // MARK: – Content router

    @ViewBuilder
    private var pillContent: some View {
        switch stateMachine.state {
        case .collapsed, .collapsing:
            NotchCollapsedView(registry: registry)
                .transition(.opacity)

        case .hovered:
            NotchCollapsedView(registry: registry)
                .transition(.opacity)

        case .expanding, .expanded:
            NotchExpandedView(
                stateMachine: stateMachine,
                registry: registry
            )
            .transition(.opacity)

        case .compactActivity:
            NotchCompactActivityView(registry: registry)
                .transition(.opacity)
        }
    }

    // MARK: – Gestures

    private func handleTap() {
        switch stateMachine.state {
        case .collapsed, .hovered:
            withAnimation(spring) {
                _ = stateMachine.transition(to: .expanded)
            }
        case .expanded:
            withAnimation(spring) {
                _ = stateMachine.transition(to: .collapsed)
            }
        default:
            break
        }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 15)
            .onEnded { value in
                if value.translation.height < -15 {
                    // Swipe up → collapse
                    withAnimation(spring) {
                        _ = stateMachine.transition(to: .collapsed)
                    }
                } else if value.translation.height > 15 {
                    // Swipe down → expand
                    withAnimation(spring) {
                        _ = stateMachine.transition(to: .expanded)
                    }
                }
            }
    }
}
