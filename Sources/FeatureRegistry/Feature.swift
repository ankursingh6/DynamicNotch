import SwiftUI
import Diagnostics

// MARK: – FeatureID

/// A type-safe identifier for a feature module.
public struct FeatureID: RawRepresentable, Hashable, Sendable, Codable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
}

public extension FeatureID {
    static let media    = FeatureID(rawValue: "media")
    static let calendar = FeatureID(rawValue: "calendar")
    static let notes    = FeatureID(rawValue: "notes")
    static let tasks    = FeatureID(rawValue: "tasks")
    static let timer    = FeatureID(rawValue: "timer")
    static let tray     = FeatureID(rawValue: "tray")
    static let mirror   = FeatureID(rawValue: "mirror")
}

// MARK: – FeatureModule protocol

/// Every feature panel implements this protocol.
/// All methods are `@MainActor` because features drive UI.
@MainActor
public protocol FeatureModule: AnyObject {
    static var id: FeatureID { get }
    var displayName: String { get }
    /// SF Symbol name for the feature tab icon.
    var symbolName: String { get }
    /// Called when the notch expands to show this feature.
    func activate() async
    /// Called when the notch collapses or switches feature.
    func deactivate() async
    /// The full expanded content view.
    func makeExpandedView() -> AnyView
    /// Optional compact indicator shown in the collapsed pill. Return nil to hide.
    func makeCompactView() -> AnyView?
}

// MARK: – AnyFeatureModule (type erasure)

/// Type-erased wrapper so FeatureRegistry can hold heterogeneous features
/// without requiring opaque types everywhere.
@MainActor
public final class AnyFeatureModule {
    public let id: FeatureID
    public let displayName: String
    public let symbolName: String

    private let _activate:    @MainActor () async -> Void
    private let _deactivate:  @MainActor () async -> Void
    private let _expanded:    @MainActor () -> AnyView
    private let _compact:     @MainActor () -> AnyView?

    public init<F: FeatureModule>(_ feature: F) {
        id          = F.id
        displayName = feature.displayName
        symbolName  = feature.symbolName
        _activate   = { await feature.activate() }
        _deactivate = { await feature.deactivate() }
        _expanded   = { feature.makeExpandedView() }
        _compact    = { feature.makeCompactView() }
    }

    public func activate()   async { await _activate() }
    public func deactivate() async { await _deactivate() }
    public func makeExpandedView() -> AnyView { _expanded() }
    public func makeCompactView()  -> AnyView? { _compact() }
}
