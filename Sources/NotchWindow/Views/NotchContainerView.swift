import SwiftUI
import FeatureRegistry
import DesignSystem
import TimerFeature
import MediaFeature

// MARK: – NotchContainerView

/// The root SwiftUI view rendered inside NotchPanel.
/// Anchors the dynamic pill directly to the top display bezel.
struct NotchContainerView: View {

    @ObservedObject var stateMachine: NotchStateMachine
    @ObservedObject var registry: FeatureRegistry
    let geometry: NotchGeometry
    let timerEngine: TimerEngine = .shared
    let mediaMonitor: MediaSessionMonitor = .shared

    private var isMirrorActive: Bool {
        registry.activeFeatureID == .mirror
    }

    private var isTimerActive: Bool {
        timerEngine.isLiveActive
    }

    private var isMediaPlaying: Bool {
        mediaMonitor.isPlaying
    }

    // Show the wide left+right ear layout when timer OR music is active
    private var showLiveEars: Bool {
        isTimerActive || isMediaPlaying
    }

    // Derived pill geometry
    private var pillWidth: CGFloat {
        switch stateMachine.state {
        case .collapsed, .collapsing:
            if showLiveEars {
                let earWidth: CGFloat = 78
                let centerGap = geometry.hasPhysicalNotch ? geometry.notchWidth : 170
                return centerGap + (earWidth * 2) + 16
            }
            return geometry.hasPhysicalNotch ? (geometry.notchWidth + 4) : 170
        case .hovered:
            if showLiveEars {
                let earWidth: CGFloat = 84
                let centerGap = geometry.hasPhysicalNotch ? geometry.notchWidth : 170
                return centerGap + (earWidth * 2) + 24
            }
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

    private var isExpanded: Bool {
        stateMachine.state == .expanded || stateMachine.state == .expanding
    }

    private var activeSpring: Animation {
        if reduceMotion {
            return .linear(duration: 0.15)
        }
        return isExpanded ? .notchExpand : .notchContract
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
                .shadow(
                    color: .black.opacity(isExpanded ? 0.45 : 0.15),
                    radius: isExpanded ? 16 : 4,
                    y: isExpanded ? 8 : 2
                )
                .animation(activeSpring, value: stateMachine.state)
                .animation(activeSpring, value: timerEngine.isLiveActive)
                .animation(activeSpring, value: mediaMonitor.isPlaying)
                .animation(.notchSnap, value: registry.activeFeatureID)
                // Gestures
                .onTapGesture { handleTap() }
                .onHover { inside in
                    if inside { stateMachine.hoverEntered() }
                    else      { stateMachine.hoverExited()  }
                }
                .gesture(swipeGesture)

        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
        case .collapsed, .collapsing, .hovered:
            NotchCollapsedView(registry: registry, notchWidth: geometry.hasPhysicalNotch ? geometry.notchWidth : 170)
                .transition(
                    .asymmetric(
                        insertion: .opacity.animation(.easeInOut(duration: 0.18).delay(0.08)),
                        removal: .opacity.animation(.easeInOut(duration: 0.10))
                    )
                )

        case .expanding, .expanded:
            NotchExpandedView(
                stateMachine: stateMachine,
                registry: registry
            )
            .transition(
                .asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.95, anchor: .top))
                        .animation(.easeInOut(duration: 0.22).delay(0.06)),
                    removal: .opacity.animation(.easeInOut(duration: 0.14))
                )
            )

        case .compactActivity:
            NotchCompactActivityView(registry: registry)
                .transition(.opacity)
        }
    }

    // MARK: – Gestures

    private func handleTap() {
        switch stateMachine.state {
        case .collapsed, .hovered:
            withAnimation(.notchExpand) {
                _ = stateMachine.transition(to: .expanded)
            }
        case .expanded:
            withAnimation(.notchContract) {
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
                    withAnimation(.notchContract) {
                        _ = stateMachine.transition(to: .collapsed)
                    }
                } else if value.translation.height > 15 {
                    // Swipe down → expand
                    withAnimation(.notchExpand) {
                        _ = stateMachine.transition(to: .expanded)
                    }
                }
            }
    }
}
