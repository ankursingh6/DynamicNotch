import SwiftUI
import DesignSystem

public struct MediaSettingsSection: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Media Player")
                .font(.notchTitle)
                .foregroundStyle(.primary)

            Text("Supports Apple Music, Spotify, and NowPlaying compatible media sessions using public MediaPlayer and AppleScript fallbacks.")
                .font(.notchBody)
                .foregroundStyle(.secondary)
        }
    }
}

public struct CalendarSettingsSection: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Calendar")
                .font(.notchTitle)
                .foregroundStyle(.primary)

            Text("Displays upcoming events and meeting links from EventKit.")
                .font(.notchBody)
                .foregroundStyle(.secondary)

            Button("Manage Calendar Permissions in System Settings") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
}

public struct NotesTasksSettingsSection: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Notes & Tasks")
                .font(.notchTitle)
                .foregroundStyle(.primary)

            Text("Local SwiftData storage for fast notes and task management. Data is persisted securely on your device.")
                .font(.notchBody)
                .foregroundStyle(.secondary)
        }
    }
}

public struct TimerSettingsSection: View {
    @Bindable var store: SettingsStore

    public init(store: SettingsStore) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Timer & Stopwatch")
                .font(.notchTitle)
                .foregroundStyle(.primary)

            Stepper("Pomodoro Work Duration: \(store.pomodoroWorkMinutes) min", value: $store.pomodoroWorkMinutes, in: 5...90, step: 5)
            Stepper("Pomodoro Break Duration: \(store.pomodoroBreakMinutes) min", value: $store.pomodoroBreakMinutes, in: 1...30, step: 1)

            Toggle("Play completion sound", isOn: $store.timerSoundEnabled)
                .toggleStyle(.switch)
        }
    }
}

public struct TraySettingsSection: View {
    @Bindable var store: SettingsStore

    public init(store: SettingsStore) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("File Tray")
                .font(.notchTitle)
                .foregroundStyle(.primary)

            Toggle("Persist Tray Items across launches", isOn: $store.trayPersistItems)
                .toggleStyle(.switch)

            Text("Uses security-scoped bookmarks to retain file access across app restarts.")
                .font(.notchCaption)
                .foregroundStyle(.secondary)
        }
    }
}

public struct CameraSettingsSection: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Camera Mirror")
                .font(.notchTitle)
                .foregroundStyle(.primary)

            Text("Provides quick glance mirror preview via AVFoundation. The camera is strictly stopped and hardware released as soon as the panel is closed or switched.")
                .font(.notchBody)
                .foregroundStyle(.secondary)

            Button("Manage Camera Permissions in System Settings") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
}

public struct ActivitiesSettingsSection: View {
    @Bindable var store: SettingsStore

    public init(store: SettingsStore) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Live Activities & Notch Indicators")
                .font(.notchTitle)
                .foregroundStyle(.primary)

            Toggle("Show Battery Status & Low Alerts", isOn: $store.showBatteryActivity)
                .toggleStyle(.switch)

            Toggle("Show Media Activity in Notch", isOn: $store.showMediaActivity)
                .toggleStyle(.switch)

            Toggle("Show Running Timer in Notch", isOn: $store.showTimerActivity)
                .toggleStyle(.switch)
        }
    }
}

public struct PrivacySettingsSection: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Privacy & Security")
                .font(.notchTitle)
                .foregroundStyle(.primary)

            Text("DynamicNotch operates completely locally. Zero analytics, zero tracking, and no unauthorized network calls. All notes, tasks, and tray metadata remain exclusively on your Mac.")
                .font(.notchBody)
                .foregroundStyle(.secondary)
        }
    }
}
