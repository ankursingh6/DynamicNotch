import AppKit
import SwiftUI
import Combine
import FeatureRegistry
import TimerFeature
import MediaFeature
import Diagnostics

// MARK: – NotchPanelController

/// Owns the NotchPanel, positions it over the notch, and wires
/// the SwiftUI NotchContainerView into NSHostingView.
///
/// Layout contract (prevents the constraint-loop crash):
///   1. Panel frame is sized dynamically strictly to the visible notch state.
///   2. NSHostingView has `sizingOptions = []` — it never resizes the panel.
///   3. `NotchPanel.setContentSize` is a no-op for belt-and-suspenders safety.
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
    private var cancellables = Set<AnyCancellable>()
    private var collapseResizeTask: Task<Void, Never>?

    // MARK: Click outside monitors
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?
    private var globalDragMonitor: Any?
    private var globalMouseUpMonitor: Any?

    // MARK: – Init

    public init(stateMachine: NotchStateMachine, registry: FeatureRegistry) {
        self.stateMachine = stateMachine
        self.registry = registry
        self.panel = NotchPanel()

        setupPanel()
        setupClickOutsideMonitors()
        setupDragMonitors()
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

        // 1. Initial frame: strictly sized to current state (starts collapsed, exactly covering notch bezel)
        let initialFrame = geo.frame(
            for: stateMachine.state,
            isMirror: registry.activeFeatureID == .mirror,
            isTimerActive: TimerEngine.shared.isLiveActive,
            isMediaPlaying: MediaSessionMonitor.shared.isPlaying
        )
        panel.setFrame(initialFrame, display: false)

        // 2. Build SwiftUI root and host it.
        let root = NotchContainerView(
            stateMachine: stateMachine,
            registry: registry,
            geometry: geo
        )

        let hosting = NSHostingView(rootView: root)
        hosting.sizingOptions = []   // prevents hosting view from resizing window
        hosting.translatesAutoresizingMaskIntoConstraints = false

        let container = NotchHitTestingContainerView()
        container.stateMachine = stateMachine
        container.registry = registry
        container.canvasSize = initialFrame.size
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
        observeStateChanges()
        log.info("Panel shown at \(initialFrame)")
    }

    // MARK: – Dynamic State Frame Updates

    private func observeStateChanges() {
        Publishers.CombineLatest(stateMachine.$state, registry.$activeFeatureID)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state, activeID in
                self?.handleStateOrFeatureChange(state: state, isMirror: activeID == .mirror)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .timerEngineStateDidChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.handleStateOrFeatureChange(
                    state: self.stateMachine.state,
                    isMirror: self.registry.activeFeatureID == .mirror
                )
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .mediaPlaybackStateDidChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.handleStateOrFeatureChange(
                    state: self.stateMachine.state,
                    isMirror: self.registry.activeFeatureID == .mirror
                )
            }
            .store(in: &cancellables)
    }

    private func handleStateOrFeatureChange(state: NotchState, isMirror: Bool) {
        guard let geo = geometry else { return }
        collapseResizeTask?.cancel()
        collapseResizeTask = nil

        let isTimerActive = TimerEngine.shared.isLiveActive
        let isMediaPlaying = MediaSessionMonitor.shared.isPlaying
        let targetFrame = geo.frame(for: state, isMirror: isMirror, isTimerActive: isTimerActive, isMediaPlaying: isMediaPlaying)
        let showLiveEars = isTimerActive || isMediaPlaying

        if state == .collapsed && !showLiveEars {
            // When collapsing to idle, wait for the smooth spring animation to fold up into the notch (340ms),
            // then shrink window to exact notch bezel so desktop below is 100% free!
            collapseResizeTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(340))
                guard let self, !Task.isCancelled, self.stateMachine.state == .collapsed else { return }
                self.applyPanelFrame(targetFrame)
            }
        } else {
            applyPanelFrame(targetFrame)
        }
    }

    private func applyPanelFrame(_ newFrame: CGRect) {
        panel.setFrame(newFrame, display: true)
        if let container = panel.contentView as? NotchHitTestingContainerView {
            container.canvasSize = newFrame.size
        }
    }

    // MARK: – Click Outside Dismissal & Drag Handling

    private func setupClickOutsideMonitors() {
        // Global monitor catches clicks outside our application in any other app
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.stateMachine.state == .expanded else { return }
                // If Tray is the active tab or drag lock is active, do not collapse when user clicks outside (e.g. to select files in Finder)
                if self.registry.activeFeatureID == .tray || self.stateMachine.isDragLocked {
                    return
                }
                withAnimation(.notchContract) {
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
                    if self.registry.activeFeatureID == .tray || self.stateMachine.isDragLocked {
                        return event
                    }
                    withAnimation(.notchContract) {
                        _ = self.stateMachine.transition(to: .collapsed)
                    }
                }
            }
            return event
        }
    }

    private func setupDragMonitors() {
        // Detect global mouse dragging (e.g., dragging files from Finder or desktop)
        globalDragMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDragged]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.registry.activeFeatureID == .tray && self.stateMachine.state == .expanded {
                    self.stateMachine.lockForDrag()
                }
            }
        }

        // When mouse releases, unlock drag state after a slight delay
        globalMouseUpMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                // Keep unlocked after mouse up
                try? await Task.sleep(for: .milliseconds(500))
                self.stateMachine.unlockDrag()
            }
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
        let isTimerActive = TimerEngine.shared.isLiveActive
        let frame = geo.frame(
            for: stateMachine.state,
            isMirror: registry.activeFeatureID == .mirror,
            isTimerActive: isTimerActive,
            isMediaPlaying: MediaSessionMonitor.shared.isPlaying
        )
        applyPanelFrame(frame)
        if let container = panel.contentView as? NotchHitTestingContainerView {
            container.notchWidth = geo.notchWidth
            container.notchHeight = geo.notchHeight
        }
        log.info("Screen changed — repositioned panel to \(frame)")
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
        let isTimerActive = TimerEngine.shared.isLiveActive
        let isMediaPlaying = MediaSessionMonitor.shared.isPlaying
        let showLiveEars = isTimerActive || isMediaPlaying
        let currentWidth: CGFloat
        let currentHeight: CGFloat
        switch sm.state {
        case .collapsed, .collapsing:
            currentWidth = showLiveEars ? (notchWidth + 156 + 16) : (notchWidth + 4)
            currentHeight = notchHeight + 1
        case .hovered:
            currentWidth = showLiveEars ? (notchWidth + 168 + 24) : max(220, notchWidth + 30)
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
