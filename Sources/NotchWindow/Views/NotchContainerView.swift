import SwiftUI
import FeatureRegistry
import DesignSystem

// MARK: – NotchContainerView

/// The root SwiftUI view rendered inside NotchPanel.
/// Fixed canvas size equals NotchGeometry.canvasSize (440 × 130).
/// The animated pill lives at the top-centre; the canvas is transparent.
struct NotchContainerView: View {

    @ObservedObject var stateMachine: NotchStateMachine
    @ObservedObject var registry: FeatureRegistry
    let geometry: NotchGeometry

    // Derived pill geometry
    private var pillWidth: CGFloat {
        switch stateMachine.state {
        case .collapsed:         return geometry.notchWidth
        case .hovered:           return geometry.notchWidth + 16
        case .expanding, .expanded: return 390
        case .compactActivity:   return 260
        case .collapsing:        return geometry.notchWidth
        }
    }

    private var pillHeight: CGFloat {
        switch stateMachine.state {
        case .collapsed:         return geometry.notchHeight
        case .hovered:           return geometry.notchHeight + 4
        case .expanding, .expanded: return 112
        case .compactActivity:   return 52
        case .collapsing:        return geometry.notchHeight
        }
    }

    private var cornerRadius: CGFloat {
        switch stateMachine.state {
        case .collapsed, .hovered, .collapsing: return geometry.notchHeight / 2
        case .expanding, .expanded, .compactActivity: return 22
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var spring: Animation {
        reduceMotion ? .linear(duration: 0.12) : .notchSpring
    }

    var body: some View {
        VStack(spacing: 0) {
            pillContent
                .frame(width: pillWidth, height: pillHeight)
                .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .background(Color.notchBackground)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
                .animation(spring, value: pillWidth)
                .animation(spring, value: pillHeight)
                .animation(spring, value: cornerRadius)
                // Gestures
                .onTapGesture { handleTap() }
                .onHover { inside in
                    if inside { stateMachine.hoverEntered() }
                    else      { stateMachine.hoverExited()  }
                }
                .gesture(swipeGesture)
                // Click-outside-to-close: handled via NSPanel mouse-event passthrough
            Spacer(minLength: 0)
        }
        .frame(
            width: geometry.canvasSize.width,
            height: geometry.canvasSize.height,
            alignment: .top
        )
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
            .transition(
                .asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.92, anchor: .top)),
                    removal:   .opacity.combined(with: .scale(scale: 0.95, anchor: .top))
                )
            )

        case .compactActivity:
            NotchCompactActivityView(registry: registry)
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
        }
    }

    // MARK: – Gestures

    private func handleTap() {
        switch stateMachine.state {
        case .collapsed, .hovered:
            stateMachine.userRequestedExpand()
            // Drive the expand transition
            withAnimation(spring) {
                stateMachine.expandDidComplete()
            }
        case .expanded:
            withAnimation(spring) {
                stateMachine.userRequestedCollapse()
                stateMachine.collapseDidComplete()
            }
        default:
            break
        }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                if value.translation.height < -20 {
                    // Swipe up → collapse
                    withAnimation(spring) {
                        stateMachine.userRequestedCollapse()
                        stateMachine.collapseDidComplete()
                    }
                } else if value.translation.height > 20 {
                    // Swipe down → expand
                    withAnimation(spring) {
                        stateMachine.userRequestedExpand()
                        stateMachine.expandDidComplete()
                    }
                }
            }
    }
}
