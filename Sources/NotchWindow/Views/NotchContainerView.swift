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
        case .collapsed, .collapsing: return geometry.notchWidth
        case .hovered:               return geometry.notchWidth + 14
        case .expanding, .expanded:  return 580
        case .compactActivity:       return 280
        }
    }

    private var pillHeight: CGFloat {
        switch stateMachine.state {
        case .collapsed, .collapsing: return geometry.notchHeight
        case .hovered:               return geometry.notchHeight + 4
        case .expanding, .expanded:  return 240
        case .compactActivity:       return 48
        }
    }

    private var cornerRadius: CGFloat {
        switch stateMachine.state {
        case .collapsed, .collapsing: return geometry.notchHeight / 2
        case .hovered:               return (geometry.notchHeight + 4) / 2
        case .expanding, .expanded:  return 24
        case .compactActivity:       return 24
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
                .shadow(color: .black.opacity(0.38), radius: 12, y: 6)
                .animation(spring, value: stateMachine.state)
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
