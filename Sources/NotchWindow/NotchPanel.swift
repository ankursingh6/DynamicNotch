import AppKit
import Diagnostics

// MARK: – NotchPanel

/// A borderless, fully transparent, non-activating NSPanel that floats
/// above all other windows and is pinned to the notch area.
///
/// Key properties:
///  • `.nonactivatingPanel` → clicking the panel does not steal key focus.
///  • `.statusBar` level  → above all normal and floating windows.
///  • Fixed frame managed exclusively by NotchPanelController.
///  • `setContentSize` is no-oped to prevent Auto Layout constraint loops.
public final class NotchPanel: NSPanel {

    // MARK: – Init

    public init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: true    // defer: prevents flushing before frame is set
        )
        configure()
    }

    // MARK: – Configuration

    private func configure() {
        isOpaque            = false
        backgroundColor     = .clear
        hasShadow           = false
        ignoresMouseEvents  = false
        isMovableByWindowBackground = false
        titlebarAppearsTransparent  = true
        titleVisibility     = .hidden
        animationBehavior   = .none  // we drive animations in SwiftUI

        // Float above everything including fullscreen apps.
        level = .statusBar
        collectionBehavior = [
            .canJoinAllSpaces,
            .stationary,
            .ignoresCycle,
            .fullScreenAuxiliary,
        ]
    }

    // MARK: – Overrides

    public override var canBecomeKey: Bool  { true  }
    public override var canBecomeMain: Bool { false }

    /// Prevent any path (Auto Layout, hosting view sizing options, etc.)
    /// from resizing the window after the controller has positioned it.
    public override func setContentSize(_ aSize: NSSize) {
        // intentionally no-op — frame is owned by NotchPanelController
    }
}
