import SwiftUI
import DesignSystem

// MARK: – SettingsView

public struct SettingsView: View {

    @State private var store = SettingsStore.shared
    @State private var selectedSection: SettingsSection = .general

    public init() {}

    public var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: $selectedSection) { section in
                Label(section.title, systemImage: section.symbolName)
                    .tag(section)
            }
            .listStyle(.sidebar)
            .frame(minWidth: 180)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    selectedSection.view(store: store)
                }
                .padding(Spacing.xl)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minWidth: 450)
        }
        .frame(minWidth: 640, minHeight: 460)
        .navigationTitle("DynamicNotch Settings")
    }
}

// MARK: – Sections enum

public enum SettingsSection: String, CaseIterable, Identifiable {
    case general, appearance, gestures, media, calendar, notesTasks, timer, tray, camera, activities, privacy

    public var id: String { rawValue }

    var title: String {
        switch self {
        case .general:    "General"
        case .appearance: "Appearance"
        case .gestures:   "Gestures"
        case .media:      "Media"
        case .calendar:   "Calendar"
        case .notesTasks: "Notes & Tasks"
        case .timer:      "Timer"
        case .tray:       "File Tray"
        case .camera:     "Camera"
        case .activities: "Live Activities"
        case .privacy:    "Privacy"
        }
    }

    var symbolName: String {
        switch self {
        case .general:    "gearshape"
        case .appearance: "paintbrush"
        case .gestures:   "hand.tap"
        case .media:      "music.note"
        case .calendar:   "calendar"
        case .notesTasks: "note.text"
        case .timer:      "timer"
        case .tray:       "tray.full"
        case .camera:     "camera.viewfinder"
        case .activities: "dot.radiowaves.left.and.right"
        case .privacy:    "lock.shield"
        }
    }

    @MainActor
    @ViewBuilder
    func view(store: SettingsStore) -> some View {
        switch self {
        case .general:    GeneralSettingsSection(store: store)
        case .appearance: AppearanceSettingsSection(store: store)
        case .gestures:   GestureSettingsSection(store: store)
        case .media:      MediaSettingsSection()
        case .calendar:   CalendarSettingsSection()
        case .notesTasks: NotesTasksSettingsSection()
        case .timer:      TimerSettingsSection(store: store)
        case .tray:       TraySettingsSection(store: store)
        case .camera:     CameraSettingsSection()
        case .activities: ActivitiesSettingsSection(store: store)
        case .privacy:    PrivacySettingsSection()
        }
    }
}
