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

    // MARK: Click outside monitors
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?

    // MARK: – Init

    public init(stateMachine: NotchStateMachine, registry: FeatureRegistry) {
        self.stateMachine = stateMachine
        self.registry = registry
        self.panel = NotchPanel()

        setupPanel()
        setupClickOutsideMonitors()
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
        hosting.sizingOptions = []   // prevents hosting view from resizing window
        hosting.translatesAutoresizingMaskIntoConstraints = false

        let container = NotchHitTestingContainerView()
        container.stateMachine = stateMachine
        container.registry = registry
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

    // MARK: – Click Outside Dismissal

    private func setupClickOutsideMonitors() {
        // Global monitor catches clicks outside our application in any other app
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.stateMachine.state == .expanded else { return }
                withAnimation(.notchSpring) {
                    _ = self.stateMachine.transition(to: .collapsed)
                }
            }
        }

        // Local monitor catches clicks inside our transparent window canvas outside the pill
        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, self.stateMachine.state == .expanded else { return event }
            let loc = event.locationInWindow
            if let container = self.panel.contentView as? NotchHitTestingContainerView {
                if !container.currentPillRect().contains(loc) {
                    withAnimation(.notchSpring) {
                        _ = self.stateMachine.transition(to: .collapsed)
                    }
                }
            }
            return event
        }
    }

    // MARK: – Show / Hide

    public func show() { panel.orderFrontRegardless() }
    public func hide() {
        panel.orderOut(nil)
        Task { @MainActor in await registry.deactivate(.mirror) }
    }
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
            Task { @MainActor in
                self?.panel.orderOut(nil)
                await self?.registry.deactivate(.mirror)
            }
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

    isolated deinit {
        if let g = globalClickMonitor { NSEvent.removeMonitor(g) }
        if let l = localClickMonitor { NSEvent.removeMonitor(l) }
    }
}

// MARK: – Hit testing container

final class NotchHitTestingContainerView: NSView {
    weak var stateMachine: NotchStateMachine?
    weak var registry: FeatureRegistry?
    var canvasSize: CGSize = .zero
    var notchWidth: CGFloat = 179
    var notchHeight: CGFloat = 32

    func currentPillRect() -> CGRect {
        guard let sm = stateMachine else { return .zero }

        let isMirror = registry?.activeFeatureID == .mirror
        let currentWidth: CGFloat
        let currentHeight: CGFloat
        switch sm.state {
        case .collapsed, .collapsing:
            currentWidth = notchWidth + 4
            currentHeight = notchHeight + 1
        case .hovered:
            currentWidth = max(220, notchWidth + 30)
            currentHeight = notchHeight + 6
        case .expanding, .expanded:
            currentWidth = isMirror ? 660 : 460
            currentHeight = isMirror ? 320 : 160
        case .compactActivity:
            currentWidth = 260
            currentHeight = 42
        }

        return CGRect(
            x: (canvasSize.width - currentWidth) / 2,
            y: canvasSize.height - currentHeight,
            width: currentWidth,
            height: currentHeight
        )
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let pillRect = currentPillRect()
        if pillRect.contains(point) {
            return super.hitTest(point)
        }
        return nil
    }
}
