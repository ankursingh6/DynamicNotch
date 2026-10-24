import AppKit

// MARK: – NotchGeometry

/// Encapsulates display-specific notch dimensions and panel placement.
/// Updated whenever screens change.
public struct NotchGeometry: Sendable, Equatable {

    // MARK: Screen reference
    /// The screen this geometry was computed for.
    public let screenFrame: CGRect
    public let scaleFactor: CGFloat

    // MARK: Notch presence
    public let hasPhysicalNotch: Bool

    // MARK: Notch rect (in screen coordinates, origin at bottom-left per AppKit)
    public let notchOrigin: CGPoint
    public let notchWidth: CGFloat
    public let notchHeight: CGFloat

    // MARK: Panel geometry
    /// Fixed canvas size of the NSPanel (≥ max expanded size).
    public let canvasSize: CGSize

    // MARK: – Computed

    public var panelOrigin: CGPoint {
        CGPoint(
            x: notchOrigin.x - (canvasSize.width - notchWidth) / 2,
            y: screenFrame.maxY - canvasSize.height
        )
    }

    public var panelFrame: CGRect {
        CGRect(origin: panelOrigin, size: canvasSize)
    }

    // MARK: – Factory

    public static func forScreen(_ screen: NSScreen) -> NotchGeometry {
        let frame = screen.frame
        let insets = screen.safeAreaInsets           // macOS 12+
        let scale  = screen.backingScaleFactor

        // Physical notch is indicated by a non-zero top safe area.
        let hasNotch = insets.top > 0

        // Height: use the safe-area inset; default 0 means no notch.
        let notchH: CGFloat = hasNotch ? insets.top : 0

        // Width: not exposed by a public API.
        // Known device widths (logical points at 2× scale):
        //   MBP 14"  ≈ 160 pt   MBP 16"  ≈ 174 pt
        // We approximate proportionally from safe area height.
        let notchW: CGFloat = hasNotch ? max(160, notchH * 4.0) : 0

        let notchX = frame.midX - notchW / 2
        let notchY = frame.maxY - notchH   // AppKit: y grows upward

        // Canvas: 440 × 130 accommodates the largest expanded state + overshoot.
        let canvas = CGSize(width: 440, height: 130)

        return NotchGeometry(
            screenFrame:       frame,
            scaleFactor:       scale,
            hasPhysicalNotch:  hasNotch,
            notchOrigin:       CGPoint(x: notchX, y: notchY),
            notchWidth:        hasNotch ? notchW : 200,   // virtual handle width
            notchHeight:       hasNotch ? notchH : 38,
            canvasSize:        canvas
        )
    }

    /// Returns geometry for the preferred screen: built-in when present, else main.
    public static func preferred() -> NotchGeometry? {
        guard let screen = preferredScreen() else { return nil }
        return forScreen(screen)
    }

    /// Built-in display (if connected), otherwise the primary screen.
    public static func preferredScreen() -> NSScreen? {
        NSScreen.screens.first { $0.localizedName.contains("Built-in") }
            ?? NSScreen.main
    }
}
