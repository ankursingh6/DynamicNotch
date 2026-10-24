import SwiftUI

// MARK: – Spring presets

public extension Animation {
    /// Standard notch open/close spring
    static let notchSpring = Animation.spring(
        response: 0.42,
        dampingFraction: 0.72,
        blendDuration: 0
    )
    /// Snappier spring for micro-interactions
    static let notchSnap = Animation.spring(
        response: 0.28,
        dampingFraction: 0.78,
        blendDuration: 0
    )
    /// Slow reveal for content fade-in
    static let notchReveal = Animation.easeInOut(duration: 0.22)
}

// MARK: – Reduced-motion support

public struct MotionSensitiveAnimation: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let standard: Animation
    let reduced: Animation

    public func body(content: Content) -> some View {
        content.animation(reduceMotion ? reduced : standard, value: UUID())
    }
}

public extension View {
    func motionSensitive(
        standard: Animation = .notchSpring,
        reduced: Animation = .linear(duration: 0.12)
    ) -> some View {
        modifier(MotionSensitiveAnimation(standard: standard, reduced: reduced))
    }
}
