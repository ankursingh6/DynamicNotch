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

    /// Dynamic frame sized strictly to the active notch state.
    /// Eliminates the giant transparent overlay so underlying desktop windows
    /// (e.g. Activity Monitor, browser tabs) receive mouse clicks and drags seamlessly.
    public func frame(for state: NotchState, isMirror: Bool, isTimerActive: Bool = false, isMediaPlaying: Bool = false) -> CGRect {
        let width: CGFloat
        let height: CGFloat
        // Either timer or media playing → show wide left+right ear layout
        let showLiveEars = isTimerActive || isMediaPlaying
        switch state {
        case .collapsed, .collapsing:
            if showLiveEars {
                let earWidth: CGFloat = 78
                let centerGap = hasPhysicalNotch ? notchWidth : 170
                width = centerGap + (earWidth * 2) + 16
                height = hasPhysicalNotch ? (notchHeight + 2) : 34
            } else {
                width = hasPhysicalNotch ? (notchWidth + 6) : 180
                height = hasPhysicalNotch ? (notchHeight + 2) : 34
            }
        case .hovered:
            if showLiveEars {
                let earWidth: CGFloat = 84
                let centerGap = hasPhysicalNotch ? notchWidth : 170
                width = centerGap + (earWidth * 2) + 24
                height = notchHeight + 6
            } else {
                width = max(220, notchWidth + 30)
                height = notchHeight + 6
            }
        case .expanding, .expanded:
            width = isMirror ? 660 : 460
            height = isMirror ? 320 : 160
        case .compactActivity:
            width = 260
            height = 42
        }

        let originX = (notchOrigin.x + notchWidth / 2) - width / 2
        let originY = screenFrame.maxY - height
        return CGRect(x: originX, y: originY, width: width, height: height)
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
