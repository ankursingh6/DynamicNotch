import AppKit
import SwiftUI
import FeatureRegistry
import NotchWindow
import MediaFeature
import CalendarFeature
import NotesFeature
import TasksFeature
import TimerFeature
import TrayFeature
import MirrorFeature
import SystemActivities
import Settings
import Diagnostics

@MainActor
public final class AppCoordinator {
    public static let shared = AppCoordinator()

    public let registry = FeatureRegistry.shared
    public let stateMachine = NotchStateMachine()
    public private(set) var panelController: NotchPanelController?
    private var statusItem: NSStatusItem?
    private let log = AppLogger(category: "AppCoordinator")

    private init() {}

    public func start() {
        log.info("Starting DynamicNotch AppCoordinator")

        // 1. Register all feature modules
        registerFeatures()

        // 2. Initialize Notch Panel Controller
        panelController = NotchPanelController(
            stateMachine: stateMachine,
            registry: registry
        )

        // 3. Start System Activities
        ActivityCoordinator.shared.startAll()

        // 4. Setup Menu Bar Status Item
        setupStatusItem()
    }

    private func registerFeatures() {
        registry.register(AnyFeatureModule(MediaFeature()))
        registry.register(AnyFeatureModule(CalendarFeature()))
        registry.register(AnyFeatureModule(NotesFeature()))
        registry.register(AnyFeatureModule(TasksFeature()))
        registry.register(AnyFeatureModule(TimerFeature()))
        registry.register(AnyFeatureModule(TrayFeature()))
        registry.register(AnyFeatureModule(MirrorFeature()))
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            button.image = NSImage(
                systemSymbolName: "menubar.dock.rectangle.badge.record",
                accessibilityDescription: "DynamicNotch"
            )
        }

        let menu = NSMenu()

        let toggleItem = NSMenuItem(
            title: "Toggle DynamicNotch",
            action: #selector(toggleNotchAction),
            keyEquivalent: "n"
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let settingsItem = NSMenuItem(
            title: "Settings...",
            action: #selector(openSettingsAction),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(
            title: "Quit DynamicNotch",
            action: #selector(quitAppAction),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
    }

    @objc private func toggleNotchAction() {
        panelController?.toggle()
    }

    @objc private func openSettingsAction() {
        SettingsCoordinator.shared.showSettings()
    }

    @objc private func quitAppAction() {
        ActivityCoordinator.shared.stopAll()
        NSApplication.shared.terminate(nil)
    }
}
