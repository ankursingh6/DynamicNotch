import AppKit
import SwiftUI
import Settings
import DesignSystem

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Run as an accessory app (lives in status bar and notch)
        NSApp.setActivationPolicy(.accessory)

        // Start coordination
        AppCoordinator.shared.start()

        // Auto-register Launch at Login so DynamicNotch starts automatically on system boot/login
        SettingsStore.shared.ensureLaunchAtLoginRegistered()

        // Close any automatically popped SwiftUI settings window on launch
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            for window in NSApp.windows where window.title.contains("Settings") {
                window.close()
            }
        }

        // On launch, expand the Dynamic Notch with a fluid spring reveal
        // so the user immediately sees it in action!
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            withAnimation(.notchExpand) {
                _ = AppCoordinator.shared.stateMachine.transition(to: .expanded)
            }
        }
    }

    // Handles double-clicking the app in Finder / /Applications / Launchpad / Spotlight
    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        withAnimation(.notchExpand) {
            _ = AppCoordinator.shared.stateMachine.transition(to: .expanded)
        }
        return true
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    public func applicationWillTerminate(_ notification: Notification) {
        Task { @MainActor in
            await AppCoordinator.shared.registry.deactivate(.mirror)
        }
    }
}
