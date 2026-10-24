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
    /// Fixed canvas size of the NSPanel (≥ max expanded size + spring margin).
    public let canvasSize: CGSize

    // MARK: – Computed

    public var panelOrigin: CGPoint {
        CGPoint(
            x: (notchOrigin.x + notchWidth / 2) - canvasSize.width / 2,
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

        var hasNotch = insets.top > 0
        var notchH: CGFloat = hasNotch ? insets.top : 34
        var notchW: CGFloat = hasNotch ? max(160, notchH * 4.0) : 180
        var notchX = frame.midX - notchW / 2
        var notchY = frame.maxY - notchH

        // Extract pixel-perfect physical notch rect from macOS auxiliary areas
        if #available(macOS 12.0, *),
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea,
           left.width > 0 && right.width > 0 {
            hasNotch = true
            notchX = left.maxX
            notchW = right.minX - left.maxX
            notchH = left.height
            notchY = frame.maxY - notchH
        }

        // Canvas: 700 × 350 accommodates both the compact expanded workspace (460 × 160)
        // and the 2x Camera Mirror workspace (660 × 320) + spring overshoot.
        let canvas = CGSize(width: 700, height: 350)

        return NotchGeometry(
            screenFrame:       frame,
            scaleFactor:       scale,
            hasPhysicalNotch:  hasNotch,
            notchOrigin:       CGPoint(x: notchX, y: notchY),
            notchWidth:        notchW,
            notchHeight:       notchH,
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
