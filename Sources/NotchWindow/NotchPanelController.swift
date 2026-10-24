import AppKit
import SwiftUI
import FeatureRegistry
import Diagnostics

// MARK: – NotchPanelController

/// Owns the NotchPanel, positions it over the notch, and wires
/// the SwiftUI NotchContainerView into NSHostingView.
///
/// Layout contract (prevents the constraint-loop crash):
///   1. Panel frame is set *before* any view is added.
///   2. NSHostingView has `sizingOptions = []` — it never resizes the panel.
///   3. SwiftUI root view has a fixed `.frame(width:height:)`.
///   4. `NotchPanel.setContentSize` is a no-op for belt-and-suspenders safety.
@MainActor
public final class NotchPanelController {

    // MARK: Dependencies
    public let stateMachine: NotchStateMachine
    public let registry: FeatureRegistry
    private let log = AppLogger(category: "NotchPanelController")

    // MARK: Panel
    private let panel: NotchPanel
    private var geometry: NotchGeometry?
    private var screenObserver: NSObjectProtocol?
    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?

    // MARK: – Init

    public init(stateMachine: NotchStateMachine, registry: FeatureRegistry) {
        self.stateMachine = stateMachine
        self.registry = registry
        self.panel = NotchPanel()

        setupPanel()
        observeScreenChanges()
        observeSleepWake()
    }

    // MARK: – Panel setup

    private func setupPanel() {
        guard let geo = NotchGeometry.preferred() else {
            log.error("No screen available — panel not shown")
            return
        }
        geometry = geo

        // 1. Position panel *before* adding views.
        panel.setFrame(geo.panelFrame, display: false)

        // 2. Build SwiftUI root and host it.
        let root = NotchContainerView(
            stateMachine: stateMachine,
            registry: registry,
            geometry: geo
        )
        .frame(width: geo.canvasSize.width, height: geo.canvasSize.height)

        let hosting = NSHostingView(rootView: root)
        hosting.sizingOptions = []   // ← prevents hosting view from resizing window
        hosting.translatesAutoresizingMaskIntoConstraints = false

        let container = NotchHitTestingContainerView()
        container.stateMachine = stateMachine
        container.canvasSize = geo.canvasSize
        container.notchWidth = geo.notchWidth
        container.notchHeight = geo.notchHeight
        container.wantsLayer = true
        container.layer?.backgroundColor = CGColor.clear
        panel.contentView = container

        container.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.topAnchor.constraint(equalTo: container.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            hosting.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: container.trailingAnchor),
        ])

        panel.orderFrontRegardless()
        log.info("Panel shown at \(geo.panelFrame)")
    }

    // MARK: – Show / Hide

    public func show() { panel.orderFrontRegardless() }
    public func hide() { panel.orderOut(nil) }
    public func toggle() {
        if panel.isVisible { hide() } else { show() }
    }

    // MARK: – Screen changes

    private func observeScreenChanges() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleScreenChange() }
        }
    }

    private func handleScreenChange() {
        guard let geo = NotchGeometry.preferred() else { return }
        geometry = geo
        panel.setFrame(geo.panelFrame, display: true)
        if let container = panel.contentView as? NotchHitTestingContainerView {
            container.canvasSize = geo.canvasSize
            container.notchWidth = geo.notchWidth
            container.notchHeight = geo.notchHeight
        }
        log.info("Screen changed — repositioned panel to \(geo.panelFrame)")
    }

    // MARK: – Sleep / Wake

    private func observeSleepWake() {
        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.panel.orderOut(nil) }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleScreenChange()
                self?.panel.orderFrontRegardless()
            }
        }
    }

    deinit {
        // NotificationCenter block observers using weak self are safe to release
    }
}

// MARK: – Hit testing container

final class NotchHitTestingContainerView: NSView {
    weak var stateMachine: NotchStateMachine?
    var canvasSize: CGSize = .zero
    var notchWidth: CGFloat = 200
    var notchHeight: CGFloat = 38

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let sm = stateMachine else { return super.hitTest(point) }

        let currentWidth: CGFloat
        let currentHeight: CGFloat
        switch sm.state {
        case .collapsed, .collapsing:
            currentWidth = notchWidth
            currentHeight = notchHeight
        case .hovered:
            currentWidth = notchWidth + 16
            currentHeight = notchHeight + 4
        case .expanding, .expanded:
            currentWidth = 390
            currentHeight = 112
        case .compactActivity:
            currentWidth = 260
            currentHeight = 52
        }

        let pillRect = CGRect(
            x: (canvasSize.width - currentWidth) / 2,
            y: canvasSize.height - currentHeight,
            width: currentWidth,
            height: currentHeight
        )

        if pillRect.contains(point) {
            return super.hitTest(point)
        } else {
            if sm.state == .expanded {
                sm.userRequestedCollapse()
                sm.collapseDidComplete()
            }
            return nil
        }
    }
}
