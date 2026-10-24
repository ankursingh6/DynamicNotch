import Foundation
import Combine
import ServiceManagement
import Diagnostics

// MARK: – SettingsStore

/// Persists all user preferences using UserDefaults.
/// Modules observe specific keys via Combine to react to changes.
@MainActor
@Observable
public final class SettingsStore {

    public static let shared = SettingsStore()
    private let defaults = UserDefaults.standard
    private let log = AppLogger(category: "Settings")

    // MARK: – General
    public var launchAtLogin: Bool {
        get { defaults.bool(forKey: Keys.launchAtLogin) }
        set {
            defaults.set(newValue, forKey: Keys.launchAtLogin)
            applyLaunchAtLogin(newValue)
        }
    }

    // MARK: – Appearance
    public var appearanceMode: AppearanceMode {
        get { AppearanceMode(rawValue: defaults.string(forKey: Keys.appearanceMode) ?? "") ?? .automatic }
        set { defaults.set(newValue.rawValue, forKey: Keys.appearanceMode) }
    }

    public var animationsEnabled: Bool {
        get { defaults.object(forKey: Keys.animationsEnabled) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.animationsEnabled) }
    }

    public var springResponse: Double {
        get { defaults.object(forKey: Keys.springResponse) as? Double ?? 0.42 }
        set { defaults.set(max(0.1, min(1.0, newValue)), forKey: Keys.springResponse) }
    }

    public var springDamping: Double {
        get { defaults.object(forKey: Keys.springDamping) as? Double ?? 0.72 }
        set { defaults.set(max(0.1, min(1.0, newValue)), forKey: Keys.springDamping) }
    }

    // MARK: – Gestures
    public var hoverToExpand: Bool {
        get { defaults.object(forKey: Keys.hoverToExpand) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.hoverToExpand) }
    }

    public var hoverCollapseDelay: Double {
        get { defaults.object(forKey: Keys.hoverCollapseDelay) as? Double ?? 0.3 }
        set { defaults.set(max(0, min(3.0, newValue)), forKey: Keys.hoverCollapseDelay) }
    }

    // MARK: – Timer
    public var pomodoroWorkMinutes: Int {
        get { defaults.object(forKey: Keys.pomodoroWork) as? Int ?? 25 }
        set { defaults.set(max(1, min(120, newValue)), forKey: Keys.pomodoroWork) }
    }

    public var pomodoroBreakMinutes: Int {
        get { defaults.object(forKey: Keys.pomodoroBreak) as? Int ?? 5 }
        set { defaults.set(max(1, min(60, newValue)), forKey: Keys.pomodoroBreak) }
    }

    public var timerSoundEnabled: Bool {
        get { defaults.object(forKey: Keys.timerSound) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.timerSound) }
    }

    // MARK: – File Tray
    public var trayPersistItems: Bool {
        get { defaults.object(forKey: Keys.trayPersist) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.trayPersist) }
    }

    // MARK: – Live activities
    public var showBatteryActivity: Bool {
        get { defaults.object(forKey: Keys.batteryActivity) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.batteryActivity) }
    }

    public var showMediaActivity: Bool {
        get { defaults.object(forKey: Keys.mediaActivity) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.mediaActivity) }
    }

    public var showTimerActivity: Bool {
        get { defaults.object(forKey: Keys.timerActivity) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.timerActivity) }
    }

    // MARK: – Private

    private init() {}

    // MARK: – Launch at Login

    public func ensureLaunchAtLoginRegistered() {
        if SMAppService.mainApp.status != .enabled {
            do {
                try SMAppService.mainApp.register()
                defaults.set(true, forKey: Keys.launchAtLogin)
                log.info("Auto-registered launch at login via SMAppService.mainApp")
            } catch {
                log.warning("Could not auto-register launch at login: \(error.localizedDescription)")
            }
        }
    }

    private func applyLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            log.info("Launch at login: \(enabled)")
        } catch {
            log.error("Failed to set launch at login: \(error.localizedDescription)")
        }
    }

    // MARK: – Keys

    private enum Keys {
        static let launchAtLogin      = "launchAtLogin"
        static let appearanceMode     = "appearanceMode"
        static let animationsEnabled  = "animationsEnabled"
        static let springResponse     = "springResponse"
        static let springDamping      = "springDamping"
        static let hoverToExpand      = "hoverToExpand"
        static let hoverCollapseDelay = "hoverCollapseDelay"
        static let pomodoroWork       = "pomodoroWorkMinutes"
        static let pomodoroBreak      = "pomodoroBreakMinutes"
        static let timerSound         = "timerSoundEnabled"
        static let trayPersist        = "trayPersistItems"
        static let batteryActivity    = "showBatteryActivity"
        static let mediaActivity      = "showMediaActivity"
        static let timerActivity      = "showTimerActivity"
    }
}

// MARK: – Enums

public enum AppearanceMode: String, CaseIterable, Sendable {
    case automatic = "automatic"
    case light     = "light"
    case dark      = "dark"

    public var displayName: String {
        switch self {
        case .automatic: "Automatic"
        case .light:     "Light"
        case .dark:      "Dark"
        }
    }
}
