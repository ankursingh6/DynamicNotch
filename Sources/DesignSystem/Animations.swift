import SwiftUI

// MARK: – Spring presets

public extension Animation {
    /// Fluid, expansive spring for opening the Dynamic Notch (Apple-tuned)
    static let notchExpand = Animation.spring(
        response: 0.38,
        dampingFraction: 0.78,
        blendDuration: 0.04
    )

    /// Snappy, smooth, elegant spring for contracting/closing back into the bezel
    static let notchContract = Animation.spring(
        response: 0.30,
        dampingFraction: 0.88,
        blendDuration: 0.04
    )

    /// Fluid, snappy native notch spring (balanced fallback)
    static let notchSpring = Animation.spring(
        response: 0.34,
        dampingFraction: 0.82,
        blendDuration: 0.04
    )

    /// Snappier spring for micro-interactions & tab switches
    static let notchSnap = Animation.spring(
        response: 0.24,
        dampingFraction: 0.85,
        blendDuration: 0
    )

    /// Smooth reveal for content fade-in
    static let notchReveal = Animation.easeInOut(duration: 0.18)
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
