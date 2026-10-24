import AppKit

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Run as an accessory app (no persistent Dock icon)
        NSApp.setActivationPolicy(.accessory)

        // Start coordination
        AppCoordinator.shared.start()

        // Close any automatically popped SwiftUI settings window on launch
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            for window in NSApp.windows where window.title.contains("Settings") {
                window.close()
            }
        }
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
