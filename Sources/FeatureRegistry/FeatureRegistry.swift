import SwiftUI
import Diagnostics
import Combine

// MARK: – FeatureRegistry

/// Central registry that manages feature modules, their active state,
/// and dispatches lifecycle calls.
///
/// All mutations happen on the main actor; observe `activeFeatureID`
/// to react to feature switches.
@MainActor
public final class FeatureRegistry: ObservableObject {

    public static let shared = FeatureRegistry()

    // MARK: Published state
    @Published public private(set) var activeFeatureID: FeatureID? = nil
    @Published public private(set) var registeredIDs: [FeatureID] = []

    // MARK: Private
    private var modules: [FeatureID: AnyFeatureModule] = [:]
    private let log = AppLogger(category: "FeatureRegistry")

    private init() {}

    // MARK: – Registration

    public func register(_ module: AnyFeatureModule) {
        guard modules[module.id] == nil else {
            log.warning("Feature '\(module.id.rawValue)' already registered — skipping duplicate.")
            return
        }
        modules[module.id] = module
        registeredIDs.append(module.id)
        log.info("Registered feature: \(module.id.rawValue)")
    }

    // MARK: – Activation

    /// Immediately update activeFeatureID synchronously to drive instant UI spring animations
    public func setActiveFeatureIDSync(_ id: FeatureID) {
        let previous = activeFeatureID
        activeFeatureID = id
        if let previous, previous != id {
            Task { await self.deactivate(previous) }
        }
    }

    /// Deactivate a specific feature module.
    public func deactivate(_ id: FeatureID) async {
        guard let module = modules[id] else { return }
        await module.deactivate()
        if activeFeatureID == id {
            activeFeatureID = nil
        }
        log.info("Deactivated feature: \(id.rawValue)")
    }

    /// Switch to the given feature. Deactivates the current one first.
    public func activate(_ id: FeatureID) async {
        guard let module = modules[id] else {
            log.error("Attempted to activate unregistered feature: \(id.rawValue)")
            return
        }
        if let current = activeFeatureID, current != id {
            await deactivate(current)
        }
        activeFeatureID = id
        await module.activate()
        log.info("Activated feature: \(id.rawValue)")
    }

    /// Deactivate whichever feature is currently active.
    public func deactivateCurrent() async {
        guard let id = activeFeatureID else { return }
        await deactivate(id)
    }

    // MARK: – View accessors

    public func expandedView(for id: FeatureID) -> AnyView? {
        modules[id]?.makeExpandedView()
    }

    public func compactView(for id: FeatureID) -> AnyView? {
        modules[id]?.makeCompactView()
    }

    public func module(for id: FeatureID) -> AnyFeatureModule? {
        modules[id]
    }

    public func allModules() -> [AnyFeatureModule] {
        registeredIDs.compactMap { modules[$0] }
    }
}
