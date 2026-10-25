import Foundation

// MARK: – NotchState

/// The canonical state machine for the notch panel.
/// Transitions are guarded — only valid paths are allowed.
public enum NotchState: Equatable, Sendable {
    case collapsed
    case hovered
    case expanding
    case expanded
    case compactActivity
    case collapsing

    // MARK: Allowed transitions
    public func canTransition(to next: NotchState) -> Bool {
        switch (self, next) {
        // Normal open path
        case (.collapsed, .hovered),
             (.collapsed, .expanding),
             (.collapsed, .expanded),
             (.hovered,   .expanding),
             (.hovered,   .expanded):
            return true
        case (.expanding, .expanded):
            return true
        // Normal close path
        case (.expanded,  .collapsing),
             (.expanded,  .collapsed),
             (.hovered,   .collapsed),
             (.expanding, .collapsed):   // cancelled before opening
            return true
        case (.collapsing, .collapsed):
            return true
        // Compact activity can appear from any idle state
        case (_, .compactActivity) where self != .expanding && self != .collapsing:
            return true
        case (.compactActivity, .collapsed),
             (.compactActivity, .expanding):
            return true
        default:
            return false
        }
    }
}

// MARK: – NotchStateMachine

/// Thread-safe (main-actor) state machine.
/// Observers can bind to `state` via Combine or `@Observable`.
@MainActor
public final class NotchStateMachine: ObservableObject {

    @Published public private(set) var state: NotchState = .collapsed

    /// How long to wait after hover exit before collapsing (seconds).
    public var hoverCollapseDelay: TimeInterval = 0.3

    /// When true (e.g. Tray drag in progress), all auto-collapse triggers are suppressed
    /// until the drag ends and the mouse button is released.
    @Published public var isDragLocked: Bool = false

    private var collapseTask: Task<Void, Never>?

    public init() {}

    // MARK: – Transition

    /// Attempt a state transition; returns `true` if it was applied.
    @discardableResult
    public func transition(to next: NotchState) -> Bool {
        guard state.canTransition(to: next) else { return false }
        collapseTask?.cancel()
        collapseTask = nil
        state = next
        return true
    }

    // MARK: – Convenience triggers

    public func hoverEntered() {
        transition(to: .hovered)
    }

    public func hoverExited() {
        guard state == .hovered else { return }
        guard !isDragLocked else { return }  // ← Tray drag: keep open
        collapseTask = Task { [weak self] in
            guard let self else { return }
            try? await Task.sleep(for: .seconds(hoverCollapseDelay))
            if !Task.isCancelled {
                self.transition(to: .collapsed)
            }
        }
    }

    public func userRequestedExpand() {
        collapseTask?.cancel()
        collapseTask = nil
        if transition(to: .expanding) {
            // After animation driver signals done it calls expandDidComplete().
        }
    }

    public func expandDidComplete() {
        transition(to: .expanded)
    }

    public func userRequestedCollapse() {
        if transition(to: .collapsing) {
            // Animation driver calls collapseDidComplete().
        }
    }

    public func collapseDidComplete() {
        transition(to: .collapsed)
    }

    public func showCompactActivity() {
        transition(to: .compactActivity)
    }

    public func dismissCompactActivity() {
        transition(to: .collapsed)
    }

    // MARK: – Drag lock helpers (called by NotchPanelController)

    /// Lock: suppress all auto-collapse while a drag is underway.
    public func lockForDrag() {
        isDragLocked = true
        collapseTask?.cancel()
        collapseTask = nil
    }

    /// Unlock: called when mouseUp fires after a drag ends.
    public func unlockDrag() {
        isDragLocked = false
    }
}
